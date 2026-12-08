SELECT 'fact_count' AS check_name,
 (SELECT count(*) FROM operational.work_order WHERE status='accepted') AS source,
 (SELECT count(*) FROM mart.fact_work_order) AS mart;
SELECT 'material_cost' AS check_name,
 (SELECT coalesce(sum(u.quantity*u.unit_price),0) FROM operational.material_usage u
 JOIN operational.operation o ON o.id=u.operation_id JOIN operational.work_order w ON w.id=o.work_order_id WHERE w.status='accepted') AS source,
 (SELECT coalesce(sum(material_cost_rub),0) FROM mart.fact_work_order) AS mart;
