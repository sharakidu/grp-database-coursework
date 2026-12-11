-- Эти три индекса добавляются в варианте «после». Индексы связей и ограничений есть в обоих замерах.

-- Обычный B-tree по времени старта помогает отобрать узкий интервал операций.
CREATE INDEX IF NOT EXISTS ix_operation_time ON operational.operation(actual_start);

-- Составной частичный B-tree хранит только активные состояния из WHERE.
-- Ключ сначала отбирает бригаду по равенству, затем ищет диапазон времени резерва.
CREATE INDEX IF NOT EXISTS ix_active_schedule ON operational.work_order(crew_id,reserved_start)
 WHERE status IN ('planned','in_progress','paused');

-- BRIN хранит границы времени по группам из двух страниц. При загрузке по времени
-- он может пропустить группы, диапазоны которых лежат вне нужного периода.
CREATE INDEX IF NOT EXISTS ix_usage_time_brin ON operational.material_usage USING brin(recorded_at) WITH(pages_per_range=2);

-- Обновляем статистику, по которой планировщик оценивает разные способы чтения.
ANALYZE;
