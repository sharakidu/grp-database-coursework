\if :{?period_from}
\else
\set period_from '2026-10-05 00:00:00+05'
\endif
\if :{?period_to}
\else
\set period_to '2026-10-06 00:00:00+05'
\endif

WITH bounds AS (
    SELECT :'period_from'::timestamptz AS t1, :'period_to'::timestamptz AS t2
), params AS (
    SELECT CASE WHEN t2 > t1 THEN tstzrange(t1, t2, '[)') END AS period
    FROM bounds
), busy_crews AS (
    SELECT DISTINCT w.crew_id
    FROM operational.work_order w
    WHERE w.crew_id IS NOT NULL
      AND (w.occupied_start IS NOT NULL OR w.status = 'planned')
      AND (CASE WHEN w.occupied_start IS NOT NULL
                THEN tstzrange(w.occupied_start, w.occupied_end, '[)')
                ELSE tstzrange(w.reserved_start, w.reserved_end, '[)') END) && (SELECT period FROM params)
), busy_equipment AS (
    SELECT DISTINCT a.equipment_id
    FROM operational.equipment_assignment a
    WHERE (a.actual_start IS NOT NULL OR NOT a.released)
      AND (CASE WHEN a.actual_start IS NOT NULL
                THEN tstzrange(a.actual_start, a.actual_end, '[)')
                ELSE tstzrange(a.reserved_start, a.reserved_end, '[)') END) && (SELECT period FROM params)
)
SELECT 'crew'::text AS resource_type, c.id, c.code
FROM operational.crew c
LEFT JOIN busy_crews b ON b.crew_id = c.id
WHERE tstzrange(c.active_from, c.active_to, '[)') @> (SELECT period FROM params)
  AND b.crew_id IS NULL
UNION ALL
SELECT 'equipment', e.id, e.inventory_number
FROM operational.equipment e
LEFT JOIN busy_equipment b ON b.equipment_id = e.id
WHERE e.available AND (SELECT period FROM params) IS NOT NULL AND b.equipment_id IS NULL
ORDER BY resource_type, id;
