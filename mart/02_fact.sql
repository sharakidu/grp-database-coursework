-- Зерно витрины — один принятый наряд. Первичный ключ по наряду исключает повтор одного факта.
CREATE TABLE IF NOT EXISTS mart.fact_work_order (
 work_order_id bigint PRIMARY KEY,
 number text NOT NULL UNIQUE,
 well_key bigint NOT NULL REFERENCES mart.dim_well,
 crew_key bigint NOT NULL REFERENCES mart.dim_crew,
 acceptance_date date NOT NULL REFERENCES mart.dim_date,
 -- Показатели уже агрегированы до наряда. По ним строятся отчёты без пересчёта каждой операции.
 duration_hours numeric NOT NULL,
 downtime_hours numeric NOT NULL,
 delay_hours numeric NOT NULL,
 operation_count integer NOT NULL,
 material_cost_rub numeric NOT NULL
);
