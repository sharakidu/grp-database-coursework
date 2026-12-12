-- Переход со старой схемы. Сохраняем строки, ключи и связи.
DROP TRIGGER IF EXISTS order_integrity ON operational.work_order;
DROP TRIGGER IF EXISTS order_integrity ON operational.operation;
DROP TRIGGER IF EXISTS order_integrity ON operational.downtime;
DROP TRIGGER IF EXISTS order_integrity ON operational.equipment_assignment;
DROP TRIGGER IF EXISTS order_integrity ON operational.material_usage;
DROP TRIGGER IF EXISTS parent_lock ON operational.operation;
DROP TRIGGER IF EXISTS parent_lock ON operational.downtime;
DROP TRIGGER IF EXISTS parent_lock ON operational.equipment_assignment;
DROP TRIGGER IF EXISTS parent_lock ON operational.material_usage;
DROP TRIGGER IF EXISTS membership_period ON operational.crew_membership;
DROP TRIGGER IF EXISTS membership_period ON operational.crew;
DROP TRIGGER IF EXISTS membership_period ON operational.employee;
DROP TRIGGER IF EXISTS membership_crew_lock ON operational.crew_membership;
DROP TRIGGER IF EXISTS employee_crew_lock ON operational.employee;

DROP FUNCTION IF EXISTS operational.deferred_order_check();
DROP FUNCTION IF EXISTS operational.membership_integrity();
DROP FUNCTION IF EXISTS operational.validate_order(bigint);
DROP FUNCTION IF EXISTS operational.lock_parent_order();
DROP FUNCTION IF EXISTS operational.lock_membership_crew();

ALTER TABLE operational.work_order
    DROP CONSTRAINT IF EXISTS work_order_priority_check,
    DROP CONSTRAINT IF EXISTS work_order_baseline_after_registration,
    DROP CONSTRAINT IF EXISTS work_order_plan_period,
    DROP CONSTRAINT IF EXISTS work_order_reservation_period,
    DROP CONSTRAINT IF EXISTS work_order_plan_within_reservation,
    DROP CONSTRAINT IF EXISTS work_order_occupation_period,
    DROP CONSTRAINT IF EXISTS work_order_execution_window,
    DROP CONSTRAINT IF EXISTS work_order_schedule_required,
    DROP CONSTRAINT IF EXISTS work_order_execution_state,
    DROP CONSTRAINT IF EXISTS work_order_acceptance,
    DROP CONSTRAINT IF EXISTS work_order_well_id_tstzrange_excl;

ALTER TABLE operational.operation
    DROP CONSTRAINT IF EXISTS operation_operation_type_check,
    DROP CONSTRAINT IF EXISTS operation_status_check,
    DROP CONSTRAINT IF EXISTS operation_check1,
    DROP CONSTRAINT IF EXISTS operation_execution_state,
    DROP CONSTRAINT IF EXISTS operation_fluid_m3_check,
    DROP CONSTRAINT IF EXISTS operation_max_pressure_mpa_check;

ALTER TABLE operational.equipment_assignment
    DROP CONSTRAINT IF EXISTS equipment_assignment_check1,
    DROP CONSTRAINT IF EXISTS equipment_assignment_check2;

ALTER TABLE operational.well DROP CONSTRAINT IF EXISTS well_trajectory_check;
ALTER TABLE operational.crew DROP CONSTRAINT IF EXISTS crew_specialization_check;
ALTER TABLE operational.equipment DROP CONSTRAINT IF EXISTS equipment_category_check;
ALTER TABLE operational.material DROP CONSTRAINT IF EXISTS material_category_check;
ALTER TABLE operational.downtime DROP CONSTRAINT IF EXISTS downtime_reason_check;
ALTER TABLE mart.dim_crew
    DROP CONSTRAINT IF EXISTS dim_crew_headcount_check,
    DROP CONSTRAINT IF EXISTS dim_crew_check,
    DROP CONSTRAINT IF EXISTS dim_crew_crew_id_tstzrange_excl;
ALTER TABLE mart.fact_work_order DROP CONSTRAINT IF EXISTS fact_work_order_number_key;

DROP INDEX IF EXISTS operational.ix_usage_operation,
    operational.ix_assignment_order, operational.ix_membership_crew,
    operational.ix_operation_time, operational.ix_active_schedule, operational.ix_usage_time_brin;
