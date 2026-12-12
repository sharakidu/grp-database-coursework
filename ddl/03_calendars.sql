-- Какой период считать занятым? Эту же функцию вызывает Q2 при поиске свободных ресурсов.
-- 1. Начался выезд — берём фактическую занятость.
-- 2. Выезд ещё не начался — учитываем действующий резерв.
-- 3. Резерв снят и выезда нет — возвращаем NULL.
-- IMMUTABLE означает, что результат зависит только от аргументов. Это нужно для индекса GiST.
-- При пустом конце факта диапазон остаётся открытым.
CREATE OR REPLACE FUNCTION operational.effective_calendar_period(
    fact_start timestamptz,
    fact_end timestamptz,
    reserve_start timestamptz,
    reserve_end timestamptz,
    reserve_active boolean
) RETURNS tstzrange LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE
        WHEN fact_start IS NOT NULL THEN tstzrange(fact_start, fact_end, '[)')
        WHEN reserve_active THEN tstzrange(reserve_start, reserve_end, '[)')
        ELSE NULL
    END
$$;

-- EXCLUDE запрещает пересечение интервалов (&&) для одной и той же бригады (=).
-- Пример. При выезде с 08:00 до 17:00 следующий выезд в 16:00 вызовет ошибку, в 17:00 допустим.
-- WHERE оставляет в индексе только назначенные бригады с фактом занятости или плановым резервом.
ALTER TABLE operational.work_order ADD CONSTRAINT crew_calendar EXCLUDE USING gist (
    crew_id WITH =,
    operational.effective_calendar_period(
        occupied_start, occupied_end, reserved_start, reserved_end, status = 'planned'
    ) WITH &&
) WHERE (crew_id IS NOT NULL AND (occupied_start IS NOT NULL OR status = 'planned'));

-- Для агрегата действует то же правило. Снятие резерва сохраняет фактический интервал.
ALTER TABLE operational.equipment_assignment ADD CONSTRAINT equipment_calendar EXCLUDE USING gist (
    equipment_id WITH =,
    operational.effective_calendar_period(
        actual_start, actual_end, reserved_start, reserved_end, NOT released
    ) WITH &&
) WHERE (actual_start IS NOT NULL OR NOT released);
