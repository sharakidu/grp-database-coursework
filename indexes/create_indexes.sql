-- Только для эксперимента. Обычная установка не создаёт этих индексов.
-- 1. Операции за сутки. B-tree на одном столбце поддерживает поиск по диапазону.
CREATE INDEX ix_operation_time ON operational.operation (actual_start);

-- 2. Техника конкретного наряда с заданной минимальной ставкой.
-- Сначала равенство по наряду, затем диапазон по ставке.
CREATE INDEX ix_assignment_rate ON operational.equipment_assignment (work_order_id, hourly_rate);

-- 3. Списания загружены по времени. BRIN хранит границы для каждой пары страниц.
CREATE INDEX ix_usage_time_brin ON operational.material_usage
    USING brin (recorded_at) WITH (pages_per_range = 2);
