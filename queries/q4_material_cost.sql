-- Q4. Количество и стоимость по каждой паре «наряд и материал».
-- Пример для GRP-2026-00361 и MAT-025. По всему наряду 4 списания, в операции № 2 только 2.
-- Итог Q4 по всем операциям составляет 4 337,402 м³ на 374 218,66 руб.
SELECT
    w.number,
    m.code,
    m.name,
    m.unit,
    sum(u.quantity) AS quantity,
    -- Цена берётся из каждой строки списания. Округляем общую сумму один раз.
    round(sum(u.quantity * u.unit_price), 2) AS material_cost_rub
FROM operational.material_usage u
JOIN operational.material m ON m.id = u.material_id
-- Списание связано с нарядом через операцию.
JOIN operational.operation o ON o.id = u.operation_id
JOIN operational.work_order w ON w.id = o.work_order_id
-- Номер наряда и код материала уникальны. Остальные поля описывают материал.
GROUP BY w.number, m.code, m.name, m.unit
ORDER BY w.number, m.code;
