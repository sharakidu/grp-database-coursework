-- Пункт 4. Выполнить целиком как сценарий. Изменения касаются только временной таблицы.
BEGIN;
CREATE TEMP TABLE expense_demo ON COMMIT DROP AS
SELECT w.number AS order_no, u.id AS line_id, c.code AS customer, c.contact_email,
       o.sequence_no AS operation_no, m.code AS material, m.unit, u.quantity, u.unit_price
FROM operational.work_order w
JOIN operational.customer c ON c.id = w.customer_id
JOIN operational.operation o ON o.work_order_id = w.id
JOIN operational.material_usage u ON u.operation_id = o.id
JOIN operational.material m ON m.id = u.material_id
-- Два списания операции № 2 наряда 361 и одно из наряда 2. У них общий заказчик.
WHERE u.id IN (4906, 4907, 16);

-- Исходная ведомость. В одной ячейке может оказаться список из двух списаний.
SELECT order_no, customer, contact_email,
       string_agg(concat(material, ' / оп. ', operation_no, ' / ', quantity, ' ', unit, ' × ', unit_price),
                  ', ' ORDER BY line_id) AS expenses
FROM expense_demo GROUP BY order_no, customer, contact_email ORDER BY order_no;

-- 1НФ. Одна строка на событие. Нумеруем строки заново внутри каждого наряда.
CREATE TEMP VIEW lines_demo AS
SELECT order_no, row_number() OVER (PARTITION BY order_no ORDER BY line_id) AS line_no,
       customer, contact_email, operation_no, material, unit, quantity, unit_price
FROM expense_demo;
-- Три аномалии. Куда вписать нового заказчика без расхода? Сколько раз надо менять контакт?
-- Что потеряем, если удалить единственную строку наряда GRP-2025-00002?
SELECT * FROM lines_demo ORDER BY order_no, line_no;

-- 2НФ. Заказчик и контакт зависят лишь от номера наряда. Переносим их в заголовок.
SELECT DISTINCT order_no, customer, contact_email FROM lines_demo ORDER BY order_no;
SELECT order_no, line_no, operation_no, material, unit, quantity, unit_price
FROM lines_demo ORDER BY order_no, line_no;

-- 3НФ. Контакт определяется заказчиком, единица определяется материалом.
SELECT DISTINCT customer, contact_email FROM lines_demo;
SELECT DISTINCT order_no, customer FROM lines_demo ORDER BY order_no;
SELECT DISTINCT material, unit FROM lines_demo ORDER BY material;
SELECT order_no, line_no, operation_no, material, quantity, unit_price
FROM lines_demo ORDER BY order_no, line_no;
ROLLBACK;
