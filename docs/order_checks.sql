-- Пункт 5. Выполнить целиком в новой консоли. Ожидаются четыре строки с совпадением имён.
-- Копируем поля и CHECK без триггеров и календарных индексов. Исходные наряды не меняются.
BEGIN;
CREATE TEMP TABLE order_demo (LIKE operational.work_order INCLUDING CONSTRAINTS) ON COMMIT DROP;
INSERT INTO order_demo
SELECT DISTINCT ON (status) *
FROM operational.work_order
WHERE status IN ('planned', 'accepted')
ORDER BY status, id;

SELECT number, status, crew_id, reserved_start, reserved_end,
       occupied_start, actual_start, actual_end, occupied_end, acceptance_number
FROM order_demo ORDER BY status;

CREATE TEMP TABLE check_results (
    example text, expected text, actual text
) ON COMMIT DROP;

-- После ошибки PostgreSQL отменяет только действие внутри блока с EXCEPTION.
-- Получаем имя нарушенного ограничения от самой базы.
DO $demo$
DECLARE
    rule_name text;
BEGIN
    BEGIN
        UPDATE order_demo SET reserved_end = NULL WHERE status = 'planned';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rule_name = CONSTRAINT_NAME;
        INSERT INTO check_results VALUES ('Нет конца резерва', 'work_order_reservation', rule_name);
    END;
    BEGIN
        UPDATE order_demo SET crew_id = NULL WHERE status = 'planned';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rule_name = CONSTRAINT_NAME;
        INSERT INTO check_results VALUES ('План без бригады', 'work_order_state', rule_name);
    END;
    BEGIN
        UPDATE order_demo SET occupied_start = actual_end WHERE status = 'accepted';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rule_name = CONSTRAINT_NAME;
        INSERT INTO check_results VALUES ('Бригада занята лишь с конца работ', 'work_order_periods', rule_name);
    END;
    BEGIN
        UPDATE order_demo SET acceptance_number = ' ' WHERE status = 'accepted';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rule_name = CONSTRAINT_NAME;
        INSERT INTO check_results VALUES ('Пустой номер акта', 'work_order_acceptance', rule_name);
    END;
    IF (SELECT count(*) FROM check_results WHERE actual = expected) <> 4 THEN
        RAISE EXCEPTION 'Проверьте версию DDL и наличие нарядов planned и accepted';
    END IF;
END $demo$;

-- В порядке четырёх правил из 01_work_order.sql.
SELECT example, expected, actual, actual = expected AS passed
FROM check_results
ORDER BY array_position(ARRAY['work_order_reservation', 'work_order_state',
                              'work_order_periods', 'work_order_acceptance'], expected);
ROLLBACK;
