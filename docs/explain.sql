-- Пункт 7. Выполнить целиком как сценарий в новой консоли после setup.
-- До и после сравниваются те же SELECT. ROLLBACK удаляет созданные здесь индексы.
-- При ошибке выполните ROLLBACK в этой же консоли.
BEGIN;

-- В каждой паре сравните название узла чтения, Buffers и Execution Time.
-- Результаты 1 и 2. B-tree находит начало суток и читает диапазон до следующих суток.
-- До
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, work_order_id
FROM operational.operation
WHERE actual_start >= '2026-10-15+05' AND actual_start < '2026-10-16+05';

CREATE INDEX ix_operation_time ON operational.operation (actual_start);
-- После
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, work_order_id
FROM operational.operation
WHERE actual_start >= '2026-10-15+05' AND actual_start < '2026-10-16+05';

-- Результаты 3 и 4. Составной B-tree сначала находит наряд, затем отбирает ставки внутри него.
-- До
EXPLAIN (ANALYZE, BUFFERS)
SELECT equipment_id
FROM operational.equipment_assignment
WHERE work_order_id = 361 AND hourly_rate >= 1900;

CREATE INDEX ix_assignment_rate ON operational.equipment_assignment (work_order_id, hourly_rate);
-- После
EXPLAIN (ANALYZE, BUFFERS)
SELECT equipment_id
FROM operational.equipment_assignment
WHERE work_order_id = 361 AND hourly_rate >= 1900;

-- Результаты 5 и 6. BRIN отбирает пары страниц по времени. Смотрите под узлом Aggregate.
-- Bitmap Heap Scan перепроверяет строки. Эффект зависит от физического порядка списаний.
-- До
EXPLAIN (ANALYZE, BUFFERS)
SELECT sum(quantity*unit_price)
FROM operational.material_usage
WHERE recorded_at >= '2026-10-15+05' AND recorded_at < '2026-10-16+05';

CREATE INDEX ix_usage_time_brin ON operational.material_usage
    USING brin (recorded_at) WITH (pages_per_range = 2);
-- После
EXPLAIN (ANALYZE, BUFFERS)
SELECT sum(quantity*unit_price)
FROM operational.material_usage
WHERE recorded_at >= '2026-10-15+05' AND recorded_at < '2026-10-16+05';

ROLLBACK;
