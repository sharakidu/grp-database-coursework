\if :{?as_of}
\else
\set as_of '2026-11-03 12:00:00+05'
\endif
WITH months AS (
 SELECT m AT TIME ZONE 'Asia/Yekaterinburg' AS month_start,
 least((m+interval '1 month') AT TIME ZONE 'Asia/Yekaterinburg',:'as_of'::timestamptz) AS month_end
 FROM generate_series('2025-01-01 00:00:00'::timestamp,date_trunc('month',:'as_of'::timestamptz AT TIME ZONE 'Asia/Yekaterinburg'),interval '1 month') m
), periods AS (
 SELECT c.id,c.code,m.month_start,greatest(m.month_start,c.active_from) AS t1,
 least(m.month_end,coalesce(c.active_to,m.month_end)) AS t2
 FROM operational.crew c CROSS JOIN months m
 WHERE c.active_from<m.month_end AND coalesce(c.active_to,m.month_end)>m.month_start
)
SELECT p.code,(p.month_start AT TIME ZONE 'Asia/Yekaterinburg')::date AS month_start,
 round(coalesce(busy.seconds,0)/3600,2) AS occupied_hours,
 round(coalesce(stops.seconds,0)/3600,2) AS downtime_hours,
 round(coalesce(busy.seconds,0)/nullif(extract(epoch FROM(p.t2-p.t1)),0)*100,2) AS calendar_utilization_pct,
 round(coalesce(stops.seconds,0)/nullif(execution.seconds,0)*100,2) AS downtime_pct_of_execution
FROM periods p
LEFT JOIN LATERAL (
 SELECT sum(extract(epoch FROM(least(coalesce(w.occupied_end,p.t2),p.t2)-greatest(w.occupied_start,p.t1)))) AS seconds
 FROM operational.work_order w WHERE w.crew_id=p.id AND w.occupied_start<p.t2 AND coalesce(w.occupied_end,p.t2)>p.t1
) busy ON true
LEFT JOIN LATERAL (
 SELECT sum(extract(epoch FROM(least(coalesce(w.actual_end,p.t2),p.t2)-greatest(w.actual_start,p.t1)))) AS seconds
 FROM operational.work_order w WHERE w.crew_id=p.id AND w.actual_start<p.t2 AND coalesce(w.actual_end,p.t2)>p.t1
) execution ON true
LEFT JOIN LATERAL (
 SELECT sum(extract(epoch FROM(least(coalesce(d.ended_at,p.t2),p.t2)-greatest(d.started_at,p.t1)))) AS seconds
 FROM operational.downtime d JOIN operational.work_order w ON w.id=d.work_order_id
 WHERE w.crew_id=p.id AND d.started_at<p.t2 AND coalesce(d.ended_at,p.t2)>p.t1
) stops ON true
ORDER BY p.month_start,p.id;
