-- Заменяем ключ витрины исходным id по таблице соответствий. Номера могут различаться.
ALTER TABLE mart.fact_work_order DROP CONSTRAINT fact_work_order_well_key_fkey;
UPDATE mart.fact_work_order f
SET well_key = w.well_id
FROM mart.dim_well w
WHERE f.well_key = w.well_key;
ALTER TABLE mart.fact_work_order RENAME COLUMN well_key TO well_id;
ALTER TABLE mart.dim_well DROP COLUMN well_key,
    DROP CONSTRAINT dim_well_well_id_key,
    ADD PRIMARY KEY (well_id);
ALTER TABLE mart.fact_work_order ADD FOREIGN KEY (well_id) REFERENCES mart.dim_well;
