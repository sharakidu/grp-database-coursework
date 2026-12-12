-- Одна строка на принятый наряд. Повторную запись того же наряда запрещает первичный ключ.
CREATE TABLE IF NOT EXISTS mart.fact_work_order (
 work_order_id smallint PRIMARY KEY,
 number text NOT NULL,
 well_id smallint NOT NULL REFERENCES mart.dim_well,
 crew_key smallint NOT NULL REFERENCES mart.dim_crew,
 acceptance_date date NOT NULL REFERENCES mart.dim_date,
 -- Показатели уже агрегированы до наряда. По ним строятся отчёты без пересчёта каждой операции.
 duration_hours numeric NOT NULL,   -- Время от начала до конца работ, включая простои.
 downtime_hours numeric NOT NULL,   -- Часть этого времени, когда работы стояли.
 delay_hours numeric NOT NULL,      -- На сколько часов вышли за исходный срок.
 operation_count integer NOT NULL,
 material_cost_rub numeric NOT NULL
);
