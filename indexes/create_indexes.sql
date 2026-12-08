-- Три исследуемых индекса; индексы PK/UNIQUE/EXCLUDE являются исходной конфигурацией.
CREATE INDEX IF NOT EXISTS ix_operation_time ON operational.operation(actual_start);
CREATE INDEX IF NOT EXISTS ix_active_schedule ON operational.work_order(crew_id,reserved_start)
 WHERE status IN ('planned','in_progress','paused');
CREATE INDEX IF NOT EXISTS ix_usage_time_brin ON operational.material_usage USING brin(recorded_at) WITH(pages_per_range=2);
ANALYZE;
