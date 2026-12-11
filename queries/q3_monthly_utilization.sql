WITH params AS (
 SELECT coalesce(nullif(current_setting('grp.as_of', true), ''), '2026-11-03 12:00:00+05')::timestamptz AS as_of
), months AS (
 SELECT m AT TIME ZONE 'Asia/Yekaterinburg' AS month_start,
 least((m+interval '1 month') AT TIME ZONE 'Asia/Yekaterinburg',p.as_of) AS month_end
 FROM params p
 JOIN LATERAL generate_series(
   timestamp '2025-01-01',date_trunc('month',p.as_of AT TIME ZONE 'Asia/Yekaterinburg'),interval '1 month'
 ) m ON true
), periods AS (
 SELECT c.id,c.code,m.month_start,greatest(m.month_start,c.active_from) AS t1,
 least(m.month_end,coalesce(c.active_to,m.month_end)) AS t2
 FROM operational.crew c
 JOIN months m ON c.active_from<m.month_end AND coalesce(c.active_to,m.month_end)>m.month_start
)
SELECT p.code,(p.month_start AT TIME ZONE 'Asia/Yekaterinburg')::date AS month_start,
 round(coalesce(totals.occupied_seconds,0)/3600,2) AS occupied_hours,
 round(coalesce(stops.seconds,0)/3600,2) AS downtime_hours,
 round(coalesce(totals.occupied_seconds,0)/nullif(extract(epoch FROM(p.t2-p.t1)),0)*100,2) AS calendar_utilization_pct,
 round(coalesce(stops.seconds,0)/nullif(totals.execution_seconds,0)*100,2) AS downtime_pct_of_execution
FROM periods p
LEFT JOIN LATERAL (
 SELECT
   sum(extract(epoch FROM(least(coalesce(w.occupied_end,p.t2),p.t2)-greatest(w.occupied_start,p.t1))))
     FILTER (WHERE w.occupied_start<p.t2 AND coalesce(w.occupied_end,p.t2)>p.t1) AS occupied_seconds,
   sum(extract(epoch FROM(least(coalesce(w.actual_end,p.t2),p.t2)-greatest(w.actual_start,p.t1))))
     FILTER (WHERE w.actual_start<p.t2 AND coalesce(w.actual_end,p.t2)>p.t1) AS execution_seconds
 FROM operational.work_order w WHERE w.crew_id=p.id
) totals ON true
LEFT JOIN LATERAL (
 SELECT sum(extract(epoch FROM(least(coalesce(d.ended_at,p.t2),p.t2)-greatest(d.started_at,p.t1)))) AS seconds
 FROM operational.downtime d JOIN operational.work_order w ON w.id=d.work_order_id
 WHERE w.crew_id=p.id AND d.started_at<p.t2 AND coalesce(d.ended_at,p.t2)>p.t1
) stops ON true
ORDER BY p.month_start,p.id;
