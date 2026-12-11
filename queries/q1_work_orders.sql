WITH params AS (
 SELECT coalesce(nullif(current_setting('grp.as_of', true), ''), '2026-11-03 12:00:00+05')::timestamptz AS as_of
)
SELECT w.number, c.name AS customer, s.code AS well, b.name AS crew,
 w.status, w.baseline_end, w.actual_end,
 CASE WHEN w.baseline_end IS NULL THEN NULL ELSE
 round(greatest(0,extract(epoch FROM(coalesce(w.actual_end,p.as_of)-w.baseline_end))/3600),2) END AS delay_hours
FROM operational.work_order w
JOIN params p ON w.registered_at<=p.as_of
JOIN operational.customer c ON c.id=w.customer_id
JOIN operational.well s ON s.id=w.well_id
LEFT JOIN operational.crew b ON b.id=w.crew_id
WHERE w.status<>'cancelled'
ORDER BY delay_hours DESC NULLS LAST,w.number;
