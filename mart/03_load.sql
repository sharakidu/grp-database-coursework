\set ON_ERROR_STOP on
\if :{?grp_installing}
\else
BEGIN ISOLATION LEVEL REPEATABLE READ;
\endif
-- Полная пересборка из истории: ключи назначаются детерминированным порядком.
TRUNCATE mart.fact_work_order,mart.dim_crew,mart.dim_well,mart.dim_date RESTART IDENTITY;
INSERT INTO mart.dim_well(well_id,code,field_name,pad_number,well_number)
 SELECT id,code,field_name,pad_number,well_number FROM operational.well ORDER BY id;
INSERT INTO mart.dim_date
 SELECT d::date,extract(year FROM d),extract(month FROM d),extract(day FROM d)
 FROM (
  SELECT least('2025-01-01'::date,min((accepted_at AT TIME ZONE 'Asia/Yekaterinburg')::date)) AS first_day,
         greatest('2027-01-31'::date,max((accepted_at AT TIME ZONE 'Asia/Yekaterinburg')::date)) AS last_day
  FROM operational.work_order WHERE status='accepted'
 ) bounds
 CROSS JOIN LATERAL generate_series(bounds.first_day,bounds.last_day,interval '1 day') d;

WITH boundaries AS (
 SELECT id AS crew_id,active_from AS t FROM operational.crew
 UNION SELECT crew_id,valid_from FROM operational.crew_membership
 UNION SELECT crew_id,valid_to FROM operational.crew_membership WHERE valid_to IS NOT NULL
), snapshots AS (
 SELECT b.crew_id,b.t,c.code,c.active_to,
  team.headcount::integer AS headcount,team.foreman_id,team.foreman
 FROM boundaries b JOIN operational.crew c ON c.id=b.crew_id
 JOIN LATERAL operational.crew_snapshot(b.crew_id,b.t) team ON true
 WHERE b.t>=c.active_from AND (c.active_to IS NULL OR b.t<c.active_to)
), changes AS (
 SELECT s.*,lag(headcount) OVER history AS previous_headcount,
            lag(foreman_id) OVER history AS previous_foreman_id
 FROM snapshots s WINDOW history AS(PARTITION BY crew_id ORDER BY t)
), versions AS (
 -- Первый снимок и изменения начинают версию. Её конец задаёт следующая версия или закрытие бригады.
 SELECT crew_id,code,foreman_id,foreman,headcount,t AS valid_from,
        least(lead(t) OVER (PARTITION BY crew_id ORDER BY t),active_to) AS valid_to
 FROM changes
 WHERE headcount IS DISTINCT FROM previous_headcount
    OR foreman_id IS DISTINCT FROM previous_foreman_id
)
INSERT INTO mart.dim_crew(crew_id,code,foreman_employee_id,foreman_name,headcount,valid_from,valid_to)
SELECT crew_id,code,foreman_id,foreman,headcount,valid_from,valid_to
FROM versions ORDER BY crew_id,valid_from;

WITH costs AS (
 SELECT o.work_order_id,sum(u.quantity*u.unit_price) AS amount
 FROM operational.material_usage u JOIN operational.operation o ON o.id=u.operation_id GROUP BY o.work_order_id
), stops AS (
 SELECT work_order_id,sum(extract(epoch FROM(ended_at-started_at))/3600) AS hours FROM operational.downtime GROUP BY work_order_id
), ops AS (
 SELECT work_order_id,count(*) AS cnt FROM operational.operation GROUP BY work_order_id
)
INSERT INTO mart.fact_work_order
SELECT w.id,w.number,s.well_key,b.crew_key,(w.accepted_at AT TIME ZONE 'Asia/Yekaterinburg')::date,
 extract(epoch FROM(w.actual_end-w.actual_start))/3600,coalesce(d.hours,0),
 greatest(0,extract(epoch FROM(w.actual_end-w.baseline_end))/3600),o.cnt,coalesce(c.amount,0)
FROM operational.work_order w JOIN mart.dim_well s ON s.well_id=w.well_id
JOIN mart.dim_crew b ON b.crew_id=w.crew_id AND tstzrange(b.valid_from,b.valid_to,'[)') @> w.actual_start
JOIN ops o ON o.work_order_id=w.id
LEFT JOIN costs c ON c.work_order_id=w.id LEFT JOIN stops d ON d.work_order_id=w.id
WHERE w.status='accepted' ORDER BY w.id;
-- Сверка на том же снимке: INNER JOIN не должен молча терять принятые наряды.
DO $$ BEGIN
 IF EXISTS(
  SELECT id FROM operational.work_order WHERE status='accepted'
  EXCEPT SELECT work_order_id FROM mart.fact_work_order
 ) OR EXISTS(
  SELECT work_order_id FROM mart.fact_work_order
  EXCEPT SELECT id FROM operational.work_order WHERE status='accepted'
 ) THEN
  RAISE EXCEPTION 'Неполный набор фактов витрины на снимке источника' USING ERRCODE='23514';
 END IF;
END $$;
\if :{?grp_installing}
\else
COMMIT;
\endif
