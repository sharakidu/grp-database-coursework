-- Q2. Бригады и агрегаты, свободные на всём запрошенном интервале.
WITH bounds AS (
    -- Начало и конец можно переопределять независимо.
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
)
-- 1. Бригада должна действовать весь период и не иметь ни одного пересечения.
SELECT 'crew'::text AS resource_type, c.id, c.code
FROM requested_period p
-- @> проверяет, что бригада действует в течение всего периода.
JOIN operational.crew c ON tstzrange(c.active_from, c.active_to, '[)') @> p.period
WHERE NOT EXISTS (
    -- w.crew_id = c.id связывает подзапрос с текущей бригадой. Это корреляция.
    -- && означает пересечение. Если нашлась хотя бы одна строка, бригада занята.
    SELECT 1
    FROM operational.work_order w
    WHERE w.crew_id = c.id
      AND (w.occupied_start IS NOT NULL OR w.status = 'planned')
      AND operational.effective_calendar_period(
          w.occupied_start, w.occupied_end,
          w.reserved_start, w.reserved_end, w.status = 'planned'
      ) && p.period
)
-- 2. Добавляем свободную технику к найденным бригадам.
UNION ALL
SELECT 'equipment', e.id, e.inventory_number
FROM requested_period p
JOIN operational.equipment e ON e.available
WHERE NOT EXISTS (
    -- Снятие резерва освобождает агрегат до старта. После старта учитывается фактическое использование.
    SELECT 1
    FROM operational.equipment_assignment a
    WHERE a.equipment_id = e.id
      AND (a.actual_start IS NOT NULL OR NOT a.released)
      AND operational.effective_calendar_period(
          a.actual_start, a.actual_end,
          a.reserved_start, a.reserved_end, NOT a.released
      ) && p.period
)
-- ID бригады и ID агрегата могут совпадать, поэтому сортируем с учётом типа ресурса.
ORDER BY resource_type, id;
