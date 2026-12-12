-- Пункт 10. Выделить весь файл и выполнить как сценарий в новой SQL-консоли.
-- Копия сохраняет формулу is_current. Рабочие строки и последовательность не меняются.
BEGIN;
CREATE TEMP TABLE crew_demo (LIKE mart.dim_crew INCLUDING GENERATED) ON COMMIT DROP;
INSERT INTO crew_demo (crew_key, crew_id, code, foreman_employee_id, foreman_name,
                       headcount, valid_from, valid_to)
SELECT crew_key, crew_id, code, foreman_employee_id, foreman_name, headcount, valid_from, valid_to
FROM mart.dim_crew WHERE crew_id = 6 AND is_current;

-- До изменения у бригады 6 одна открытая версия.
SELECT crew_id, crew_key, foreman_name, valid_from, valid_to, is_current FROM crew_demo;

-- 1. Закрываем прежнюю версию. PostgreSQL сам меняет is_current на false.
UPDATE crew_demo SET valid_to = '2027-01-01 00:00+05' WHERE is_current;

-- 2. С той же границы открываем новую версию с другим бригадиром.
-- Отрицательный ключ и имя используются только в этом учебном примере.
INSERT INTO crew_demo (crew_key, crew_id, code, foreman_employee_id, foreman_name,
                       headcount, valid_from, valid_to)
SELECT -1, crew_id, code, -1, 'Новый бригадир', headcount, valid_to, 'infinity'
FROM crew_demo WHERE NOT is_current;

-- 3. В итоге две строки с одним crew_id и разными crew_key. Только вторая версия открыта.
-- Общая граница принадлежит новой версии, так как конец каждого периода исключён.
SELECT crew_id, crew_key, foreman_name, valid_from, valid_to, is_current
FROM crew_demo ORDER BY valid_from;
ROLLBACK;
