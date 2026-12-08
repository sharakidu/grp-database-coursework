CREATE TABLE IF NOT EXISTS mart.fact_work_order (
 work_order_id bigint PRIMARY KEY,
 number text NOT NULL UNIQUE,
 well_key bigint NOT NULL REFERENCES mart.dim_well,
 crew_key bigint NOT NULL REFERENCES mart.dim_crew,
 acceptance_date date NOT NULL REFERENCES mart.dim_date,
 duration_hours numeric NOT NULL,
 downtime_hours numeric NOT NULL,
 delay_hours numeric NOT NULL,
 operation_count integer NOT NULL,
 material_cost_rub numeric NOT NULL
);
