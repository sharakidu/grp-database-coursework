-- Сокращаем проверки на существующих таблицах. Строки и ссылки сохраняются.
ALTER TABLE operational.work_order
    DROP CONSTRAINT IF EXISTS work_order_schedule,
    DROP CONSTRAINT IF EXISTS work_order_reservation,
    DROP CONSTRAINT IF EXISTS work_order_state,
    DROP CONSTRAINT IF EXISTS work_order_execution,
    DROP CONSTRAINT IF EXISTS work_order_acceptance,
    DROP CONSTRAINT IF EXISTS work_order_periods,
    DROP CONSTRAINT IF EXISTS work_order_work_type_check,
    DROP CONSTRAINT IF EXISTS crew_calendar;

ALTER TABLE operational.equipment_assignment DROP CONSTRAINT IF EXISTS equipment_calendar;

ALTER TABLE operational.operation
    DROP CONSTRAINT IF EXISTS operation_actual_dates,
    DROP CONSTRAINT IF EXISTS operation_planned_end_check,
    DROP CONSTRAINT IF EXISTS operation_actual_end_check,
    DROP CONSTRAINT IF EXISTS operation_stage_no_check,
    DROP CONSTRAINT IF EXISTS operation_check;

ALTER TABLE operational.equipment_assignment
    DROP CONSTRAINT IF EXISTS equipment_assignment_hourly_rate_check,
    DROP CONSTRAINT IF EXISTS equipment_assignment_actual_end_check,
    DROP CONSTRAINT IF EXISTS equipment_assignment_actual_dates,
    ADD CONSTRAINT equipment_assignment_actual_dates CHECK (
        actual_end IS NULL OR (actual_start IS NOT NULL AND actual_end > actual_start)
    );

ALTER TABLE operational.well DROP CONSTRAINT IF EXISTS well_depth_m_check;
ALTER TABLE operational.employee DROP CONSTRAINT IF EXISTS employee_check;

ALTER TABLE operational.operation DROP CONSTRAINT IF EXISTS operation_sequence_no_check;
ALTER TABLE operational.material DROP CONSTRAINT IF EXISTS material_unit_check;
ALTER TABLE operational.crew_membership DROP CONSTRAINT IF EXISTS crew_membership_role_check;
ALTER TABLE operational.downtime
    DROP CONSTRAINT IF EXISTS downtime_check,
    DROP CONSTRAINT IF EXISTS downtime_ended_at_check;
