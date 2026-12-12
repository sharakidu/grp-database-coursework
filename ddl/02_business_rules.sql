-- Триггер вызывается для каждой изменяемой строки. OLD хранит прежние значения, NEW — новые.
-- BEFORE позволяет проверить или исправить NEW до записи. RETURN NEW передаёт строку на сохранение.
-- 1. Наряд. База сравнивает два состояния, поэтому здесь нужен триггер.
-- IS DISTINCT FROM замечает даже замену заполненного срока на NULL. Код 23514 означает нарушение проверки.
CREATE OR REPLACE FUNCTION operational.guard_order_update()
RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
BEGIN
    IF OLD.baseline_end IS NOT NULL AND NEW.baseline_end IS DISTINCT FROM OLD.baseline_end THEN
        RAISE EXCEPTION 'Исходный согласованный срок неизменяем' USING ERRCODE = '23514';
    END IF;

    -- После старта сохраняем назначенную бригаду и сам факт начала работ.
    IF OLD.actual_start IS NOT NULL AND
       (NEW.actual_start IS NULL OR NEW.crew_id IS DISTINCT FROM OLD.crew_id) THEN
        RAISE EXCEPTION 'Нельзя стереть начало работы или сменить бригаду после старта' USING ERRCODE = '23514';
    END IF;

    -- Принятый наряд остаётся в истории витрины.
    IF OLD.status = 'accepted' AND NEW.status <> 'accepted' THEN
        RAISE EXCEPTION 'Нельзя отменить приёмку наряда' USING ERRCODE = '23514';
    END IF;

    -- Отмена освобождает резервы. Записи назначений сохраняются.
    IF NEW.status = 'cancelled' AND OLD.status <> 'cancelled' THEN
        UPDATE equipment_assignment
        SET released = true
        WHERE work_order_id = NEW.id AND NOT released;
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE TRIGGER order_update
    BEFORE UPDATE ON operational.work_order
    FOR EACH ROW EXECUTE FUNCTION operational.guard_order_update();

-- 2. Материал. После первого списания смена единицы исказила бы историю.
-- Например, 100 кг в старой записи внезапно превратились бы в 100 литров.
-- WHEN у триггера запускает проверку только при реальной смене единицы.
CREATE OR REPLACE FUNCTION operational.guard_material_unit()
RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM material_usage WHERE material_id = OLD.id
    ) THEN
        RAISE EXCEPTION 'Нельзя менять базовую единицу материала с историей расхода' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE TRIGGER material_unit_history
    BEFORE UPDATE OF unit ON operational.material
    FOR EACH ROW WHEN (OLD.unit <> NEW.unit)
    EXECUTE FUNCTION operational.guard_material_unit();

-- 3. Списание. FOR SHARE удерживает строку материала до конца транзакции.
-- Если одновременно меняют единицу, второй запрос дождётся завершения первого.
-- PERFORM выполняет запрос без сохранения результата. Нам нужна только блокировка.
CREATE OR REPLACE FUNCTION operational.lock_usage_material()
RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
BEGIN
    PERFORM 1 FROM material WHERE id = NEW.material_id FOR SHARE;
    RETURN NEW;
END $$;

CREATE OR REPLACE TRIGGER usage_material_lock
    BEFORE INSERT OR UPDATE OF material_id ON operational.material_usage
    FOR EACH ROW EXECUTE FUNCTION operational.lock_usage_material();

-- 4. Назначение. Если наряд уже отменён, новое назначение сразу сохраняем без резерва.
-- Блокировка согласует это правило со сменой статуса наряда.
CREATE OR REPLACE FUNCTION operational.release_cancelled_assignment()
RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
DECLARE order_status text;
BEGIN
    SELECT status INTO order_status FROM work_order WHERE id = NEW.work_order_id FOR SHARE;
    IF order_status = 'cancelled' THEN
        NEW.released := true;
    END IF;
    RETURN NEW;
END $$;

CREATE OR REPLACE TRIGGER cancelled_assignment_release
    BEFORE INSERT OR UPDATE OF work_order_id, released ON operational.equipment_assignment
    FOR EACH ROW WHEN (NOT NEW.released)
    EXECUTE FUNCTION operational.release_cancelled_assignment();
