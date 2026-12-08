SELECT w.number,m.code,m.name,m.unit,
 sum(u.quantity) AS quantity,
 round(sum(u.quantity*u.unit_price),2) AS material_cost_rub
FROM operational.material_usage u
JOIN operational.material m ON m.id=u.material_id
JOIN operational.operation o ON o.id=u.operation_id
JOIN operational.work_order w ON w.id=o.work_order_id
GROUP BY w.id,w.number,m.id,m.code,m.name,m.unit
ORDER BY w.number,m.code;
