-- Квартал определяется датой приёмки. Весь простой и расход наряда относятся к этому кварталу.
CREATE OR REPLACE VIEW mart.v_well_quarterly AS
SELECT date_trunc('quarter', f.acceptance_date::timestamp)::date AS quarter_start,
       w.well_id,
       w.code AS well_code,
       w.field_name,
       count(*) AS accepted_orders,
       sum(f.downtime_hours) AS downtime_hours,
       sum(f.material_cost_rub) AS material_cost_rub
FROM mart.fact_work_order f
JOIN mart.dim_well w USING (well_key)
GROUP BY quarter_start, w.well_id, w.code, w.field_name;

COMMENT ON VIEW mart.v_well_quarterly IS
  'Принятые наряды по скважинам и кварталам приёмки. Простои и стоимость материалов относятся к кварталу приёмки наряда целиком.';
