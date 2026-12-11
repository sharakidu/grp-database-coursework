WITH bounds AS (
 SELECT
   coalesce(nullif(current_setting('grp.period_from', true), ''), '2026-10-05 00:00:00+05')::timestamptz AS t1,
   coalesce(nullif(current_setting('grp.period_to', true), ''), '2026-10-06 00:00:00+05')::timestamptz AS t2
), params AS (
 SELECT CASE WHEN t2 > t1 THEN tstzrange(t1,t2,'[)') END AS period
 FROM bounds
)
SELECT 'crew'::text AS resource_type,c.id,c.code
FROM params p
JOIN operational.crew c ON tstzrange(c.active_from,c.active_to,'[)') @> p.period
WHERE NOT EXISTS (
 SELECT 1 FROM operational.work_order w
 WHERE w.crew_id=c.id
   AND (w.occupied_start IS NOT NULL OR w.status='planned')
   AND operational.effective_calendar_period(
         w.occupied_start,w.occupied_end,w.reserved_start,w.reserved_end,w.status='planned'
       ) && p.period
)
UNION ALL
SELECT 'equipment',e.id,e.inventory_number
FROM params p
JOIN operational.equipment e ON e.available
WHERE p.period IS NOT NULL AND NOT EXISTS (
 SELECT 1 FROM operational.equipment_assignment a
 WHERE a.equipment_id=e.id
   AND (a.actual_start IS NOT NULL OR NOT a.released)
   AND operational.effective_calendar_period(
         a.actual_start,a.actual_end,a.reserved_start,a.reserved_end,NOT a.released
       ) && p.period
)
ORDER BY resource_type,id;
