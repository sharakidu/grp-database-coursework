SET LOCAL search_path TO operational, public;

INSERT INTO crew (id, code, name, specialization, active_from)
VALUES (920001, 'TEST-C', 'Проверка', 'universal', '2025-01-01+05');
INSERT INTO employee (id, personnel_number, full_name, qualification, employed_from)
VALUES (920001, 'TEST-E', 'Проверка', 'foreman', '2025-01-01+05');
INSERT INTO crew_membership (employee_id, crew_id, role, valid_from)
VALUES (920001, 920001, 'foreman', '2025-01-01+05');
INSERT INTO equipment (id, inventory_number, category, model)
VALUES (920001, 'TEST-EQ', 'pump', 'Проверка');

INSERT INTO work_order (id, number, customer_id, well_id, crew_id, work_type, reason, priority, status,
                        registered_at, baseline_end, planned_start, planned_end, reserved_start, reserved_end,
                        actual_start, actual_end, occupied_start, occupied_end, accepted_at, acceptance_number,
                        material_confirmed)
VALUES
 (920001, 'FIX-A', 1, 1, 920001, 'single', 'Проверка', 1, 'accepted', '2027-01-01+05',
  '2027-02-01 01:00+05', '2027-01-31 22:00+05', '2027-02-01 02:00+05',
  '2027-01-31 21:00+05', '2027-02-01 03:00+05', '2027-01-31 22:00+05', '2027-02-01 02:00+05',
  '2027-01-31 21:00+05', '2027-02-01 03:00+05', '2027-02-01 04:00+05', 'FIX-ACT-A', true),
 (920002, 'FIX-B', 1, 2, 920001, 'single', 'Проверка', 1, 'accepted', '2027-01-01+05',
  '2027-02-02 02:00+05', '2027-02-02 00:00+05', '2027-02-02 02:00+05',
  '2027-02-01 23:00+05', '2027-02-02 03:00+05', '2027-02-02 00:00+05', '2027-02-02 02:00+05',
  '2027-02-01 23:00+05', '2027-02-02 03:00+05', '2027-02-02 04:00+05', 'FIX-ACT-B', true);

INSERT INTO operation (id, work_order_id, sequence_no, operation_type, stage_no, status,
                       planned_start, planned_end, actual_start, actual_end)
SELECT id, id, 1, 'injection', 1, 'completed', planned_start, planned_end, actual_start, actual_end
FROM work_order WHERE id IN (920001, 920002);
INSERT INTO equipment_assignment (work_order_id, equipment_id, reserved_start, reserved_end,
                                  actual_start, actual_end, hourly_rate, released)
SELECT id, 920001, reserved_start, reserved_end, occupied_start, occupied_end, 100, true
FROM work_order WHERE id IN (920001, 920002);
INSERT INTO material_usage (operation_id, material_id, recorded_at, quantity, unit_price)
VALUES (920001, 1, '2027-01-31 23:00+05', 2, 10), (920001, 1, '2027-02-01 01:00+05', 3, 12),
       (920002, 1, '2027-02-02 01:00+05', 1, 10);
INSERT INTO downtime (work_order_id, started_at, ended_at, reason, comment)
VALUES (920001, '2027-01-31 23:30+05', '2027-02-01 00:30+05', 'weather', 'Граница месяца');

SET CONSTRAINTS ALL IMMEDIATE;
CREATE TEMP VIEW test_work_order AS SELECT * FROM operational.work_order WHERE id IN (920001, 920002);
