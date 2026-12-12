-- PostgreSQL проверяет диапазон при каждом преобразовании. Установка выполняется в транзакции.
-- Пересоздаём объекты, определения которых ссылаются на изменяемые столбцы.

DROP TRIGGER IF EXISTS usage_material_lock ON operational.material_usage;
DROP TRIGGER IF EXISTS cancelled_assignment_release ON operational.equipment_assignment;

ALTER TABLE operational.customer ALTER COLUMN id TYPE smallint;
ALTER TABLE operational.well ALTER COLUMN id TYPE smallint;
ALTER TABLE operational.crew ALTER COLUMN id TYPE smallint;
ALTER TABLE operational.employee ALTER COLUMN id TYPE smallint;
ALTER TABLE operational.crew_membership
    ALTER COLUMN id TYPE smallint,
    ALTER COLUMN employee_id TYPE smallint,
    ALTER COLUMN crew_id TYPE smallint;
ALTER TABLE operational.work_order
    ALTER COLUMN id TYPE smallint,
    ALTER COLUMN customer_id TYPE smallint,
    ALTER COLUMN well_id TYPE smallint,
    ALTER COLUMN crew_id TYPE smallint;
ALTER TABLE operational.operation
    ALTER COLUMN id TYPE smallint,
    ALTER COLUMN work_order_id TYPE smallint;
ALTER TABLE operational.equipment ALTER COLUMN id TYPE smallint;
ALTER TABLE operational.equipment_assignment
    ALTER COLUMN id TYPE smallint,
    ALTER COLUMN work_order_id TYPE smallint,
    ALTER COLUMN equipment_id TYPE smallint;
ALTER TABLE operational.material ALTER COLUMN id TYPE smallint;
ALTER TABLE operational.material_usage
    ALTER COLUMN id TYPE smallint,
    ALTER COLUMN operation_id TYPE smallint,
    ALTER COLUMN material_id TYPE smallint;
ALTER TABLE operational.downtime
    ALTER COLUMN id TYPE smallint,
    ALTER COLUMN work_order_id TYPE smallint;

ALTER TABLE mart.dim_well
    ALTER COLUMN well_key TYPE smallint,
    ALTER COLUMN well_id TYPE smallint;
ALTER TABLE mart.dim_crew
    ALTER COLUMN crew_key TYPE smallint,
    ALTER COLUMN crew_id TYPE smallint,
    ALTER COLUMN foreman_employee_id TYPE smallint;
ALTER TABLE mart.fact_work_order
    ALTER COLUMN work_order_id TYPE smallint,
    ALTER COLUMN well_key TYPE smallint,
    ALTER COLUMN crew_key TYPE smallint;

-- Сохраняем состояние identity и ограничиваем его последовательность диапазоном smallint.
DO $$
DECLARE identity_sequence text;
BEGIN
    FOR identity_sequence IN
        SELECT pg_get_serial_sequence(format('%I.%I', table_schema, table_name), column_name)
        FROM information_schema.columns
        WHERE table_schema IN ('operational', 'mart')
          AND data_type = 'smallint' AND is_identity = 'YES'
    LOOP
        EXECUTE format('ALTER SEQUENCE %s AS smallint', identity_sequence);
    END LOOP;
END $$;
