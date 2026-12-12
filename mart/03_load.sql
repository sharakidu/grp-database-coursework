\set ON_ERROR_STOP on
-- При установке транзакцию открывает setup. При отдельном обновлении открываем её здесь.
\if :{?grp_installing}
\else
BEGIN ISOLATION LEVEL REPEATABLE READ;
\endif

-- Витрина пересобирается целиком. Вставки в фиксированном порядке дают те же ключи на тех же данных.
TRUNCATE mart.fact_work_order, mart.dim_crew, mart.dim_well, mart.dim_date RESTART IDENTITY;

INSERT INTO mart.dim_well (well_id, code, field_name, pad_number, well_number)
SELECT id, code, field_name, pad_number, well_number
FROM operational.well
ORDER BY id;

-- Базовый календарь покрывает учебный период и расширяется до крайних дат приёмки.
INSERT INTO mart.dim_date (date_key, year, month, day)
WITH bounds AS (
    SELECT
        least('2025-01-01'::date, min((accepted_at AT TIME ZONE 'Asia/Yekaterinburg')::date)) AS first_day,
        greatest('2027-01-31'::date, max((accepted_at AT TIME ZONE 'Asia/Yekaterinburg')::date)) AS last_day
    FROM operational.work_order
    WHERE status = 'accepted'
), days AS (
    SELECT generate_series(first_day::timestamp, last_day::timestamp, interval '1 day')::date AS d
    FROM bounds
)
SELECT d, extract(year FROM d), extract(month FROM d), extract(day FROM d)
FROM days;

-- SCD-2. Состав может измениться при открытии бригады, начале или окончании участия сотрудника.
WITH boundaries AS (
    SELECT id AS crew_id, active_from AS snapshot_at FROM operational.crew
    UNION
    SELECT crew_id, valid_from FROM operational.crew_membership
    UNION
    SELECT crew_id, valid_to FROM operational.crew_membership WHERE valid_to IS NOT NULL
), snapshots AS (
    -- Для каждой точки получаем состав, если бригада ещё действует.
    SELECT b.crew_id, b.snapshot_at, c.code, c.active_to,
           team.headcount::integer AS headcount, team.foreman_id, team.foreman
    FROM boundaries b
    JOIN operational.crew c ON c.id = b.crew_id
    JOIN LATERAL operational.crew_snapshot(b.crew_id, b.snapshot_at) team ON true
    WHERE b.snapshot_at >= c.active_from
      AND (c.active_to IS NULL OR b.snapshot_at < c.active_to)
), changes AS (
    -- LAG даёт предыдущие значения для той же бригады.
    SELECT s.*,
           lag(headcount) OVER history AS previous_headcount,
           lag(foreman_id) OVER history AS previous_foreman_id
    FROM snapshots s
    WINDOW history AS (PARTITION BY crew_id ORDER BY snapshot_at)
), versions AS (
    -- Оставляем первый снимок и изменения численности или бригадира.
    -- LEAD видит только начала версий. Последнюю закрывает дата завершения работы бригады.
    -- Если дата закрытия отсутствует, верхняя граница infinity даёт is_current = true.
    SELECT crew_id, code, foreman_id, foreman, headcount,
           snapshot_at AS valid_from,
           coalesce(
               lead(snapshot_at) OVER (PARTITION BY crew_id ORDER BY snapshot_at),
               active_to,
               'infinity'::timestamptz
           ) AS valid_to
    FROM changes
    WHERE headcount IS DISTINCT FROM previous_headcount
       OR foreman_id IS DISTINCT FROM previous_foreman_id
)
INSERT INTO mart.dim_crew (crew_id, code, foreman_employee_id, foreman_name, headcount, valid_from, valid_to)
SELECT crew_id, code, foreman_id, foreman, headcount, valid_from, valid_to
FROM versions
ORDER BY crew_id, valid_from;

-- Сначала получаем по одной строке на наряд из каждого источника. Так JOIN не размножит суммы и счётчики.
WITH costs AS (
    SELECT o.work_order_id, sum(u.quantity * u.unit_price) AS amount
    FROM operational.material_usage u
    JOIN operational.operation o ON o.id = u.operation_id
    GROUP BY o.work_order_id
), stops AS (
    -- В витрину входит только часть простоя внутри фактических работ.
    SELECT d.work_order_id, sum(greatest(0, extract(epoch FROM (
        least(d.ended_at, w.actual_end) - greatest(d.started_at, w.actual_start)
    ))) / 3600) AS hours
    FROM operational.downtime d
    JOIN operational.work_order w ON w.id = d.work_order_id
    WHERE w.status = 'accepted'
    GROUP BY d.work_order_id
), ops AS (
    SELECT work_order_id, count(*) AS operation_count
    FROM operational.operation
    GROUP BY work_order_id
)
INSERT INTO mart.fact_work_order (
    work_order_id, number, well_id, crew_key, acceptance_date,
    duration_hours, downtime_hours, delay_hours, operation_count, material_cost_rub
)
SELECT
    w.id, w.number, w.well_id, b.crew_key,
    (w.accepted_at AT TIME ZONE 'Asia/Yekaterinburg')::date,
    extract(epoch FROM (w.actual_end - w.actual_start)) / 3600,
    coalesce(d.hours, 0),
    greatest(0, extract(epoch FROM (w.actual_end - w.baseline_end)) / 3600),
    coalesce(o.operation_count, 0),
    coalesce(c.amount, 0)
FROM operational.work_order w
-- Версию бригады выбираем на старт наряда. По дате приёмки строятся календарные отчёты.
JOIN mart.dim_crew b ON b.crew_id = w.crew_id
                   AND tstzrange(b.valid_from, b.valid_to, '[)') @> w.actual_start
LEFT JOIN ops o ON o.work_order_id = w.id
LEFT JOIN costs c ON c.work_order_id = w.id
LEFT JOIN stops d ON d.work_order_id = w.id
WHERE w.status = 'accepted'
ORDER BY w.id;

-- Сверяем ID в обе стороны. Если JOIN потерял принятый наряд или добавил лишний факт, загрузка откатывается.
DO $$
BEGIN
    IF EXISTS (
        SELECT id FROM operational.work_order WHERE status = 'accepted'
        EXCEPT
        SELECT work_order_id FROM mart.fact_work_order
    ) OR EXISTS (
        SELECT work_order_id FROM mart.fact_work_order
        EXCEPT
        SELECT id FROM operational.work_order WHERE status = 'accepted'
    ) THEN
        RAISE EXCEPTION 'Неполный набор фактов витрины на снимке источника' USING ERRCODE = '23514';
    END IF;
END $$;
\if :{?grp_installing}
\else
COMMIT;
\endif
