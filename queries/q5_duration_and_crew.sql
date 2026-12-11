WITH durations AS (
 SELECT w.*,extract(epoch FROM(actual_end-actual_start))/3600 AS hours,
 avg(extract(epoch FROM(actual_end-actual_start))/3600) OVER(PARTITION BY work_type) AS avg_hours
 FROM operational.work_order w WHERE status='accepted'
)
SELECT d.number,d.work_type,round(d.hours,2) AS duration_hours,
 round(d.avg_hours,2) AS category_avg_hours,
 b.code,team.foreman,team.headcount
FROM durations d JOIN operational.crew b ON b.id=d.crew_id
JOIN LATERAL operational.crew_snapshot(d.crew_id,d.actual_start) team ON true
WHERE d.hours>d.avg_hours
ORDER BY d.hours-d.avg_hours DESC,d.number;
