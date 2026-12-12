-- Q3. Сколько времени бригада занята и какую часть работы занимают простои?
-- Одна строка на бригаду и месяц. В конце считаем два процента с разными знаменателями.
WITH params AS (
    SELECT coalesce(nullif(current_setting('grp.as_of', true), ''),
                    '2026-11-03 12:00:00+05')::timestamptz AS as_of
), months AS (
    -- 1. Календарь. Последний месяц заканчивается в момент среза.
    SELECT m::date AS month_start,
           m AT TIME ZONE 'Asia/Yekaterinburg' AS starts,
           least((m + interval '1 month') AT TIME ZONE 'Asia/Yekaterinburg', as_of) AS ends
    FROM params
    JOIN generate_series(timestamp '2025-01-01', as_of AT TIME ZONE 'Asia/Yekaterinburg',
                         interval '1 month') AS series(m) ON m < (as_of AT TIME ZONE 'Asia/Yekaterinburg')
), funds AS (
    -- 2. Фонд времени. Оставляем ту часть месяца, когда бригада существовала.
    SELECT c.id, c.code, m.month_start,
           greatest(m.starts, c.active_from) AS start_at,
           least(m.ends, c.active_to) AS end_at
    FROM months m
    JOIN operational.crew c ON c.active_from < m.ends
                           AND (c.active_to IS NULL OR c.active_to > m.starts)
), orders AS (
    -- 3. Разрезаем выезд по границе месяца. От 21:00 до 03:00 получится по 3 часа в каждом месяце.
    -- Занятость включает подготовку. Начало и конец самих работ нужны для подсчёта простоев.
    SELECT f.id, f.month_start, w.id AS order_id,
           least(w.occupied_end, f.end_at) - greatest(w.occupied_start, f.start_at) AS busy,
           CASE WHEN w.actual_start IS NOT NULL THEN greatest(w.actual_start, f.start_at) END AS started,
           least(w.actual_end, f.end_at) AS finished
    FROM funds f
    JOIN operational.work_order w ON w.crew_id = f.id
        AND w.occupied_start < f.end_at
        AND (w.occupied_end IS NULL OR w.occupied_end > f.start_at)
), totals AS (
    -- 4. Складываем секунды отдельно для выездов и для самих работ на скважине.
    SELECT id, month_start,
           sum(extract(epoch FROM busy)) AS busy_sec,
           sum(extract(epoch FROM finished - started)) FILTER (WHERE started < finished) AS work_sec
    FROM orders
    GROUP BY id, month_start
), stops AS (
    -- 5. Отдельно суммируем простои, иначе два простоя удвоят длительность наряда.
    SELECT o.id, o.month_start,
           sum(greatest(0, extract(epoch FROM
               least(d.ended_at, o.finished) - greatest(d.started_at, o.started)))) AS stop_sec
    FROM orders o
    JOIN operational.downtime d ON d.work_order_id = o.order_id
    WHERE o.started < o.finished
    GROUP BY o.id, o.month_start
)
-- 6. LEFT JOIN сохраняет месяцы без выездов. Занятость в них нулевая.
-- Занятость делим на фонд, простой на время работ. NULLIF исключает деление на ноль.
SELECT f.code, f.month_start,
       round(coalesce(t.busy_sec, 0) / 3600, 2) AS occupied_hours,
       round(coalesce(s.stop_sec, 0) / 3600, 2) AS downtime_hours,
       round(100 * coalesce(t.busy_sec, 0) / extract(epoch FROM f.end_at - f.start_at), 2)
           AS calendar_utilization_pct,
       round(100 * coalesce(s.stop_sec, 0) / nullif(t.work_sec, 0), 2) AS downtime_pct_of_execution
FROM funds f
LEFT JOIN totals t USING (id, month_start)
LEFT JOIN stops s USING (id, month_start)
ORDER BY f.month_start, f.id;
