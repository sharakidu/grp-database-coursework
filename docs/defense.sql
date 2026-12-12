-- Защита. В DBeaver ставьте курсор внутрь одного SELECT и нажимайте ⌘Enter на Mac.
-- Все запросы здесь только читают данные. Для проверки версии перед показом есть preflight.sql.

-- 1–3. Один наряд на одну скважину. На схемах проследите три внешних ключа.
-- У новой заявки бригада может отсутствовать, поэтому здесь LEFT JOIN.
SELECT w.number, c.code AS customer, s.code AS well, b.code AS crew, w.status
FROM operational.work_order w
JOIN operational.customer c ON c.id = w.customer_id
JOIN operational.well s ON s.id = w.well_id
LEFT JOIN operational.crew b ON b.id = w.crew_id
WHERE w.number = 'GRP-2026-00361';

-- 4. Почему пары «операция и материал» недостаточно для ключа?
-- У двух списаний одной операции разные id и цены. Дальше откройте normalization.sql.
SELECT u.id, o.sequence_no AS operation_no, m.code, u.quantity, m.unit, u.unit_price
FROM operational.work_order w
JOIN operational.operation o ON o.work_order_id = w.id
JOIN operational.material_usage u ON u.operation_id = o.id
JOIN operational.material m ON m.id = u.material_id
WHERE w.number = 'GRP-2026-00361' AND o.sequence_no = 2 AND m.code = 'MAT-025'
ORDER BY u.id;

-- 5. В исходном DDL откройте «6. Наряд». Здесь видны тип и обязательность каждого поля.
-- int2 означает smallint. NO в is_nullable означает NOT NULL.
SELECT column_name, udt_name, is_nullable,
       col_description('operational.work_order'::regclass, ordinal_position) AS meaning
FROM information_schema.columns
WHERE table_schema = 'operational' AND table_name = 'work_order'
ORDER BY ordinal_position;

-- У наряда пять CHECK. Один задаёт допустимые статусы, ещё четыре проверяют сочетания полей.
-- EXCLUDE сравнивает разные наряды. В order_checks.sql показаны четыре ошибки одной строки.
SELECT CASE contype WHEN 'c' THEN 'CHECK' WHEN 'x' THEN 'EXCLUDE' END AS "Тип",
       conname AS "Ограничение",
       obj_description(oid, 'pg_constraint') AS "Что проверяет база"
FROM pg_constraint
WHERE conrelid = 'operational.work_order'::regclass AND contype IN ('c', 'x')
ORDER BY "Что проверяет база";

-- Пример из базы. Выезд длится 31 час, сами работы 26 часов, просрочка 8 часов.
-- Вычитание двух timestamptz даёт интервал. EXTRACT(EPOCH) переводит его в секунды.
SELECT number,
       round(extract(epoch FROM occupied_end - occupied_start) / 3600, 2) AS "Занятость, ч",
       round(extract(epoch FROM actual_end - actual_start) / 3600, 2) AS "Работы, ч",
       round(greatest(0, extract(epoch FROM actual_end - baseline_end) / 3600), 2) AS "Просрочка, ч"
FROM operational.work_order
WHERE number = 'GRP-2026-00361';

-- 6. В таблице 8 799 событий. На одной операции бывает несколько списаний.
SELECT count(*) AS "Списания", count(DISTINCT operation_id) AS "Операции со списаниями"
FROM operational.material_usage;

-- 7. У наряда три постоянных индекса. Они обеспечивают PK, UNIQUE и EXCLUDE.
-- Три дополнительных индекса на других таблицах показываем через explain.sql.
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'operational' AND tablename = 'work_order'
ORDER BY indexname;

-- 8. Открывайте файлы queries/q1…q5 по одному. В каждом выполняйте весь запрос вместе с WITH.
-- Q2 показывает корреляцию, Q3 — этапы WITH, Q5 — среднее с сохранением строк.

-- 9. У первой бригады в январе 2025 года занято 16,60% доступного времени.
-- Если бригада не задана или ещё не работала в этом периоде, долю определить нельзя.
SELECT round(operational.crew_utilization(
           1, '2025-01-01+05', '2025-02-01+05', '2026-11-03 12:00+05'), 6) AS "Доля",
       operational.crew_utilization(
           NULL, '2025-01-01+05', '2025-02-01+05', '2026-11-03 12:00+05') AS "Нет ID",
       operational.crew_utilization(
           1, '2024-01-01+05', '2024-02-01+05', '2026-11-03 12:00+05') AS "Нет фонда";

-- 10. У одной бригады три версии. Сначала сменился бригадир, затем численность.
-- Найдите версию 2. Она уже закрыта, но наряд 361 ссылается именно на неё.
SELECT f.number, d.crew_id, d.crew_key, d.foreman_employee_id, d.headcount, d.is_current
FROM mart.fact_work_order f
JOIN mart.dim_crew d ON d.crew_key = f.crew_key
WHERE f.number IN ('GRP-2025-00001', 'GRP-2026-00361', 'GRP-2026-00541')
ORDER BY d.valid_from;

-- Текущий состав выбираем по флагу. Смену бригадира на копии показывает scd2.sql.
SELECT code, foreman_name, headcount
FROM mart.dim_crew
WHERE is_current
ORDER BY code;

-- Почему в витрине 550 строк, хотя нарядов 720? Каждая строка — один принятый наряд.
SELECT count(*) AS "Всего", count(*) FILTER (WHERE status = 'accepted') AS "Принято",
       (SELECT count(*) FROM mart.fact_work_order) AS "В витрине"
FROM operational.work_order;

-- 11. Откройте README в репозитории. Покажите запуск, диаграммы и выводы по индексам.
