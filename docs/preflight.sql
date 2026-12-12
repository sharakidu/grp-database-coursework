-- Перед защитой. Запускайте по одному запросу в новой консоли. Данные не меняются.
-- 1. В локальной базе ожидаем grp_course_current. При чистой установке имя по умолчанию grp_course.
-- Нужны smallint, well_id и пустые настройки дат. Если даты переопределены, откройте новую консоль.
SELECT current_database() AS "База", current_setting('server_version') AS "PostgreSQL",
       (SELECT data_type FROM information_schema.columns
        WHERE table_schema = 'operational' AND table_name = 'work_order' AND column_name = 'id') AS "Тип ID",
       (SELECT column_name FROM information_schema.columns
        WHERE table_schema = 'mart' AND table_name = 'fact_work_order' AND column_name = 'well_id') AS "Скважина",
       concat_ws(' ', current_setting('grp.as_of', true), current_setting('grp.period_from', true),
                 current_setting('grp.period_to', true)) AS "Свои даты";

-- 2. Для стандартного набора все строки должны дать OK. Расхождение требует проверки версии и данных.
SELECT item AS "Что сверяем", expected AS "Ожидаем", actual AS "Получили",
       CASE WHEN actual = expected THEN 'OK' ELSE 'Проверить' END AS "Итог"
FROM (VALUES
    ('Таблицы учёта', 12, (SELECT count(*) FROM information_schema.tables
                         WHERE table_schema = 'operational' AND table_type = 'BASE TABLE')),
    ('Наряды', 720, (SELECT count(*) FROM operational.work_order)),
    ('Операции', 4739, (SELECT count(*) FROM operational.operation)),
    ('Списания', 8799, (SELECT count(*) FROM operational.material_usage)),
    ('Проверки CHECK наряда', 5, (SELECT count(*) FROM pg_constraint
                                WHERE conrelid = 'operational.work_order'::regclass AND contype = 'c')),
    ('Индексы наряда', 3, (SELECT count(*) FROM pg_indexes
                          WHERE schemaname = 'operational' AND tablename = 'work_order')),
    ('Индексы обеих схем', 30, (SELECT count(*) FROM pg_indexes WHERE schemaname IN ('operational','mart'))),
    ('Принятые наряды', 550, (SELECT count(*) FROM operational.work_order WHERE status = 'accepted')),
    ('Факты витрины', 550, (SELECT count(*) FROM mart.fact_work_order)),
    ('Версии бригад', 13, (SELECT count(*) FROM mart.dim_crew)),
    ('Открытые версии', 6, (SELECT count(*) FROM mart.dim_crew WHERE is_current))
) AS checks(item, expected, actual);

-- 3. Если попросят показать все индексы. Ожидаем 16 PK, 9 UNIQUE и 5 EXCLUDE.
SELECT n.nspname AS schema_name, t.relname AS table_name, i.relname AS index_name,
       CASE c.contype WHEN 'p' THEN 'PK' WHEN 'u' THEN 'UNIQUE' WHEN 'x' THEN 'EXCLUDE'
            ELSE 'дополнительный' END AS purpose
FROM pg_index x
JOIN pg_class t ON t.oid = x.indrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
JOIN pg_class i ON i.oid = x.indexrelid
LEFT JOIN pg_constraint c ON c.conindid = i.oid AND c.contype IN ('p', 'u', 'x')
WHERE n.nspname IN ('operational', 'mart')
ORDER BY schema_name, table_name, purpose;
