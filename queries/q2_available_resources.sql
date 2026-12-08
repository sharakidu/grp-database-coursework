\if :{?period_from}
\else
\set period_from '2026-10-05 00:00:00+05'
\endif
\if :{?period_to}
\else
\set period_to '2026-10-06 00:00:00+05'
\endif
WITH params AS (
 SELECT :'period_from'::timestamptz AS t1, :'period_to'::timestamptz AS t2
), free AS (
 SELECT 'crew'::text AS resource_type,c.id,c.code
 FROM operational.crew c CROSS JOIN params p
 WHERE p.t2>p.t1 AND tstzrange(c.active_from,c.active_to,'[)') @> tstzrange(p.t1,p.t2,'[)')
 AND NOT EXISTS (
  SELECT 1 FROM operational.work_order w
  WHERE w.crew_id=c.id
   AND ((w.occupied_start IS NULL AND w.status='planned' AND tstzrange(w.reserved_start,w.reserved_end,'[)') && tstzrange(p.t1,p.t2,'[)'))
    OR (w.occupied_start IS NOT NULL AND tstzrange(w.occupied_start,w.occupied_end,'[)') && tstzrange(p.t1,p.t2,'[)')))
 )
 UNION ALL
 SELECT 'equipment',e.id,e.inventory_number
 FROM operational.equipment e CROSS JOIN params p
 WHERE e.available AND p.t2>p.t1 AND NOT EXISTS (
  SELECT 1 FROM operational.equipment_assignment a
  WHERE a.equipment_id=e.id
    AND ((a.actual_start IS NULL AND NOT a.released AND tstzrange(a.reserved_start,a.reserved_end,'[)') && tstzrange(p.t1,p.t2,'[)'))
     OR (a.actual_start IS NOT NULL AND tstzrange(a.actual_start,a.actual_end,'[)') && tstzrange(p.t1,p.t2,'[)')))
 )
)
SELECT * FROM free ORDER BY resource_type,id;
