-- 1. Наряд и его связи на КМД, ЛМД и ФМД.
-- Исходный срок нужен для просрочки. Резерв и фактическая занятость нужны для календаря.
SELECT w.number, c.name AS customer, s.code AS well, b.code AS crew, w.status,
       w.baseline_end, w.planned_start, w.planned_end,
       w.reserved_start, w.reserved_end, w.actual_start, w.actual_end,
       w.occupied_start, w.occupied_end, w.accepted_at
FROM operational.work_order w
JOIN operational.customer c ON c.id = w.customer_id
JOIN operational.well s ON s.id = w.well_id
LEFT JOIN operational.crew b ON b.id = w.crew_id
WHERE w.number = 'GRP-2026-00361';

-- 2. Связь наряда с операциями и расходом. Цена хранится у каждого списания.
SELECT o.sequence_no, o.operation_type, m.code AS material, m.unit,
       u.quantity, u.unit_price
FROM operational.work_order w
JOIN operational.operation o ON o.work_order_id = w.id
JOIN operational.material_usage u ON u.operation_id = o.id
JOIN operational.material m ON m.id = u.material_id
WHERE w.number = 'GRP-2026-00361' AND m.code = 'MAT-025'
ORDER BY o.sequence_no, u.id;

-- 3. Два наряда одной бригады до и после смены бригадира.
-- crew_key выбирается на фактическое начало работ.
SELECT f.number, w.actual_start, d.crew_key, d.foreman_name, d.headcount,
       d.valid_from, d.valid_to, f.duration_hours, f.material_cost_rub
FROM mart.fact_work_order f
JOIN operational.work_order w ON w.id = f.work_order_id
JOIN mart.dim_crew d ON d.crew_key = f.crew_key
WHERE f.number IN ('GRP-2025-00001', 'GRP-2026-00361')
ORDER BY w.actual_start;

-- 4. Индекс назначений техники для того же наряда.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, equipment_id, reserved_start, reserved_end
FROM operational.equipment_assignment
WHERE work_order_id = 361;

-- 5. Функция PL/pgSQL. Обычный расчёт, отсутствующий вход и нулевой фонд.
SELECT round(operational.crew_utilization(
         1, '2025-01-01 00:00+05', '2025-02-01 00:00+05', '2026-11-03 12:00+05'
       ), 6) AS utilization,
       operational.crew_utilization(
         NULL, '2025-01-01 00:00+05', '2025-02-01 00:00+05', '2026-11-03 12:00+05'
       ) AS missing_crew,
       operational.crew_utilization(
         1, '2024-01-01 00:00+05', '2024-02-01 00:00+05', '2026-11-03 12:00+05'
       ) AS zero_fund;
