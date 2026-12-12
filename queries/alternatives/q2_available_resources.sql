-- Вариант Q2 через LEFT JOIN. Сначала собираем занятые ресурсы, затем исключаем их из результата.
WITH bounds AS (
    SELECT
        coalesce(nullif(current_setting('grp.period_from', true), ''),
                 '2026-10-05 00:00:00+05')::timestamptz AS search_start,
        coalesce(nullif(current_setting('grp.period_to', true), ''),
                 '2026-10-06 00:00:00+05')::timestamptz AS search_end
), requested_period AS (
    -- [) включает начало и исключает конец. При неверных границах нет строки для поиска.
    SELECT tstzrange(search_start, search_end, '[)') AS period
    FROM bounds
    WHERE search_start < search_end
), busy_crews AS (
    -- Любое совпадение исключит ресурс. Удалять дубликаты перед JOIN не требуется.
    SELECT w.crew_id
    FROM operational.work_order w
    WHERE w.crew_id IS NOT NULL
      AND (w.occupied_start IS NOT NULL OR w.status = 'planned')
      AND operational.effective_calendar_period(
            w.occupied_start, w.occupied_end, w.reserved_start, w.reserved_end, w.status = 'planned'
          ) && (SELECT period FROM requested_period)
), busy_equipment AS (
    SELECT a.equipment_id
    FROM operational.equipment_assignment a
    WHERE (a.actual_start IS NOT NULL OR NOT a.released)
      AND operational.effective_calendar_period(
            a.actual_start, a.actual_end, a.reserved_start, a.reserved_end, NOT a.released
          ) && (SELECT period FROM requested_period)
)
SELECT 'crew'::text AS resource_type, c.id, c.code
FROM operational.crew c
LEFT JOIN busy_crews b ON b.crew_id = c.id
-- Если совпадения со списком занятых нет, LEFT JOIN возвращает NULL в b.crew_id.
WHERE tstzrange(c.active_from, c.active_to, '[)') @> (SELECT period FROM requested_period)
  AND b.crew_id IS NULL
UNION ALL
SELECT 'equipment', e.id, e.inventory_number
FROM operational.equipment e
LEFT JOIN busy_equipment b ON b.equipment_id = e.id
WHERE e.available
  AND (SELECT period FROM requested_period) IS NOT NULL
  AND b.equipment_id IS NULL
ORDER BY resource_type, id;
