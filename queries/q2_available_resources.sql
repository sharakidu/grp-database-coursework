\if :{?period_from}
\else
\set period_from '2026-10-05 00:00:00+05'
\endif
\if :{?period_to}
\else
\set period_to '2026-10-06 00:00:00+05'
\endif
WITH params AS (
 SELECT CASE WHEN t2 > t1 THEN tstzrange(t1,t2,'[)') END AS period
 FROM (
  SELECT :'period_from'::timestamptz AS t1, :'period_to'::timestamptz AS t2
 ) bounds
), free AS (
 SELECT 'crew'::text AS resource_type,c.id,c.code
 FROM operational.crew c
 WHERE tstzrange(c.active_from,c.active_to,'[)') @> (SELECT period FROM params)
 AND NOT EXISTS (
  SELECT 1 FROM operational.work_order w
  WHERE w.crew_id=c.id
   AND ((w.occupied_start IS NULL AND w.status='planned' AND tstzrange(w.reserved_start,w.reserved_end,'[)') && (SELECT period FROM params))
    OR (w.occupied_start IS NOT NULL AND tstzrange(w.occupied_start,w.occupied_end,'[)') && (SELECT period FROM params)))
 )
 UNION ALL
 SELECT 'equipment',e.id,e.inventory_number
 FROM operational.equipment e
 WHERE e.available AND (SELECT period FROM params) IS NOT NULL AND NOT EXISTS (
  SELECT 1 FROM operational.equipment_assignment a
  WHERE a.equipment_id=e.id
    AND ((a.actual_start IS NULL AND NOT a.released AND tstzrange(a.reserved_start,a.reserved_end,'[)') && (SELECT period FROM params))
     OR (a.actual_start IS NOT NULL AND tstzrange(a.actual_start,a.actual_end,'[)') && (SELECT period FROM params)))
 )
)
SELECT * FROM free ORDER BY resource_type,id;
