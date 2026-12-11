SET search_path TO operational, public;

-- BEFORE проверяет изменение наряда, пока доступны его старые и новые значения.
CREATE FUNCTION guard_order_update() RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
DECLARE previous_crew bigint;
BEGIN
 IF TG_OP<>'INSERT' THEN previous_crew:=OLD.crew_id; END IF;
 -- Запуск наряда и правка состава берут одну блокировку бригады.
 -- Проверка наличия бригадира учитывает изменение, которое зафиксировалось первым.
 PERFORM 1 FROM crew WHERE id IN (previous_crew,NEW.crew_id) ORDER BY id FOR UPDATE;
 IF TG_OP='UPDATE' THEN
  -- Согласованный срок сохраняется для расчёта просрочки. Начатый наряд сохраняет свою бригаду.
  IF OLD.baseline_end IS NOT NULL AND NEW.baseline_end IS DISTINCT FROM OLD.baseline_end THEN
   RAISE EXCEPTION 'Исходный согласованный срок неизменяем' USING ERRCODE='23514';
  END IF;
  IF OLD.actual_start IS NOT NULL AND NEW.crew_id IS DISTINCT FROM OLD.crew_id THEN
   RAISE EXCEPTION 'Нельзя менять бригаду начатого наряда' USING ERRCODE='23514';
  END IF;
  -- Для каждого исходного статуса указаны допустимые следующие состояния.
  IF NEW.status<>OLD.status AND NOT (
   CASE OLD.status
    WHEN 'new' THEN NEW.status IN ('approved','cancelled')
    WHEN 'approved' THEN NEW.status IN ('planned','cancelled')
    WHEN 'planned' THEN NEW.status IN ('in_progress','cancelled')
    WHEN 'in_progress' THEN NEW.status IN ('paused','completed','terminated')
    WHEN 'paused' THEN NEW.status IN ('in_progress','terminated')
    WHEN 'completed' THEN NEW.status='accepted'
    ELSE false
   END
  ) THEN
   RAISE EXCEPTION 'Недопустимый переход состояния: % -> %',OLD.status,NEW.status USING ERRCODE='23514';
  END IF;
 END IF;
 -- При отмене освобождаем резервы агрегатов, сохраняя записи назначений.
 IF NEW.status='cancelled' THEN
  UPDATE equipment_assignment SET released=true WHERE work_order_id=NEW.id;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER order_update
 BEFORE INSERT OR UPDATE ON work_order
 FOR EACH ROW EXECUTE FUNCTION guard_order_update();

-- Изменение дочерней строки блокирует наряд. Если строку переносим, блокируем оба наряда.
-- Материал блокируем для согласования первого списания с возможной сменой его единицы.
CREATE FUNCTION lock_parent_order() RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
DECLARE old_id bigint; new_id bigint;
BEGIN
 IF TG_TABLE_NAME='material_usage' THEN
  IF TG_OP<>'INSERT' THEN PERFORM 1 FROM material WHERE id=OLD.material_id FOR SHARE; END IF;
  IF TG_OP<>'DELETE' THEN PERFORM 1 FROM material WHERE id=NEW.material_id FOR SHARE; END IF;
  IF TG_OP<>'INSERT' THEN SELECT work_order_id INTO old_id FROM operation WHERE id=OLD.operation_id; END IF;
  IF TG_OP<>'DELETE' THEN SELECT work_order_id INTO new_id FROM operation WHERE id=NEW.operation_id; END IF;
 ELSE
  IF TG_OP<>'INSERT' THEN old_id:=OLD.work_order_id; END IF;
  IF TG_OP<>'DELETE' THEN new_id:=NEW.work_order_id; END IF;
 END IF;
 PERFORM 1 FROM work_order WHERE id IN (old_id,new_id) ORDER BY id FOR UPDATE;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;

-- Проверки между таблицами собраны в одной функции для всех затронутых нарядов.
-- Для временных диапазонов @> означает «содержит диапазон или момент».
CREATE FUNCTION validate_order(p_id bigint) RETURNS void LANGUAGE plpgsql SET search_path TO operational, public AS $$
DECLARE w work_order%ROWTYPE; c crew%ROWTYPE;
BEGIN
 SELECT * INTO w FROM work_order WHERE id=p_id;
 IF NOT FOUND THEN RETURN; END IF;
 -- Резерв и занятость входят в период деятельности бригады. На дату старта нужен бригадир.
 IF w.crew_id IS NOT NULL THEN
  SELECT * INTO c FROM crew WHERE id=w.crew_id;
  IF (w.reserved_start IS NOT NULL AND NOT tstzrange(c.active_from,c.active_to,'[)') @> tstzrange(w.reserved_start,w.reserved_end,'[)')) OR
     (w.occupied_start IS NOT NULL AND NOT tstzrange(c.active_from,c.active_to,'[)') @> tstzrange(w.occupied_start,w.occupied_end,'[)')) THEN
   RAISE EXCEPTION 'Наряд % за пределами деятельности бригады',p_id USING ERRCODE='23514';
  END IF;
  IF w.actual_start IS NOT NULL AND NOT EXISTS(SELECT 1 FROM crew_membership WHERE crew_id=w.crew_id AND role='foreman' AND tstzrange(valid_from,valid_to,'[)') @> w.actual_start) THEN
   RAISE EXCEPTION 'Нет бригадира на начало наряда %',p_id USING ERRCODE='23514';
  END IF;
 END IF;
 -- План операции относится к плану наряда, а её фактические даты и простой — к факту наряда.
 IF EXISTS(SELECT 1 FROM operation o WHERE o.work_order_id=p_id AND (
   NOT tstzrange(w.planned_start,w.planned_end,'[)') @> tstzrange(o.planned_start,o.planned_end,'[)') OR
   (o.actual_start IS NOT NULL AND (w.actual_start IS NULL OR NOT tstzrange(w.actual_start,w.actual_end,'[)') @> tstzrange(o.actual_start,o.actual_end,'[)'))))) THEN
  RAISE EXCEPTION 'Операция за пределами наряда %',p_id USING ERRCODE='23514';
 END IF;
 IF EXISTS(SELECT 1 FROM downtime d WHERE d.work_order_id=p_id AND
  (w.actual_start IS NULL OR NOT tstzrange(w.actual_start,w.actual_end,'[)') @> tstzrange(d.started_at,d.ended_at,'[)'))) THEN
  RAISE EXCEPTION 'Простой за пределами наряда %',p_id USING ERRCODE='23514';
 END IF;
 -- Резерв агрегата должен укладываться в резерв наряда, фактическое использование — в занятость бригады.
 IF EXISTS(SELECT 1 FROM equipment_assignment a WHERE a.work_order_id=p_id AND (
   (w.status='cancelled' AND NOT a.released) OR
   NOT tstzrange(w.reserved_start,w.reserved_end,'[)') @> tstzrange(a.reserved_start,a.reserved_end,'[)') OR
   (a.actual_start IS NOT NULL AND (w.occupied_start IS NULL OR NOT tstzrange(w.occupied_start,w.occupied_end,'[)') @> tstzrange(a.actual_start,a.actual_end,'[)'))))) THEN
  RAISE EXCEPTION 'Некорректное назначение оборудования наряда %',p_id USING ERRCODE='23514';
 END IF;
 -- Списание относится к моменту внутри фактического интервала операции.
 IF EXISTS(SELECT 1 FROM material_usage u JOIN operation o ON o.id=u.operation_id WHERE o.work_order_id=p_id AND
   (o.actual_start IS NULL OR NOT tstzrange(o.actual_start,o.actual_end,'[)') @> u.recorded_at)) THEN
  RAISE EXCEPTION 'Расход вне времени операции наряда %',p_id USING ERRCODE='23514';
 END IF;
 -- Для завершения и приёмки нужна хотя бы одна операция, и все операции должны быть завершены.
 IF w.status IN ('completed','accepted') AND (
  NOT EXISTS(SELECT 1 FROM operation WHERE work_order_id=p_id) OR
  EXISTS(SELECT 1 FROM operation WHERE work_order_id=p_id AND status<>'completed')) THEN
  RAISE EXCEPTION 'Не завершены операции наряда %',p_id USING ERRCODE='23514';
 END IF;
 -- Отмена возможна до начала работ, поэтому уже начатые операции и назначения проверяем отдельно.
 IF w.status='cancelled' AND (EXISTS(SELECT 1 FROM operation WHERE work_order_id=p_id AND actual_start IS NOT NULL) OR
    EXISTS(SELECT 1 FROM equipment_assignment WHERE work_order_id=p_id AND actual_start IS NOT NULL)) THEN
  RAISE EXCEPTION 'Нельзя отменить выполненные события наряда %',p_id USING ERRCODE='23514';
 END IF;
END $$;

-- При переносе дочерней строки проверяем оба наряда, при изменении внутри одного — один.
CREATE FUNCTION deferred_order_check() RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
DECLARE old_id bigint; new_id bigint;
BEGIN
 IF TG_TABLE_NAME='work_order' THEN
  IF TG_OP<>'INSERT' THEN old_id:=OLD.id; END IF;
  IF TG_OP<>'DELETE' THEN new_id:=NEW.id; END IF;
 ELSIF TG_TABLE_NAME='material_usage' THEN
  IF TG_OP<>'INSERT' THEN SELECT work_order_id INTO old_id FROM operation WHERE id=OLD.operation_id; END IF;
  IF TG_OP<>'DELETE' THEN SELECT work_order_id INTO new_id FROM operation WHERE id=NEW.operation_id; END IF;
 ELSE
  IF TG_OP<>'INSERT' THEN old_id:=OLD.work_order_id; END IF;
  IF TG_OP<>'DELETE' THEN new_id:=NEW.work_order_id; END IF;
 END IF;
 IF old_id IS NOT NULL THEN PERFORM validate_order(old_id); END IF;
 IF new_id IS NOT NULL AND new_id IS DISTINCT FROM old_id THEN PERFORM validate_order(new_id); END IF;
 RETURN NULL;
END $$;

-- BEFORE-триггеры берут блокировки в момент записи, а отложенные AFTER-триггеры
-- проверяют итог к COMMIT. Так наряд и его операции можно согласованно править одной транзакцией.
CREATE CONSTRAINT TRIGGER order_integrity
 AFTER INSERT OR UPDATE OR DELETE ON work_order
 DEFERRABLE INITIALLY DEFERRED
 FOR EACH ROW EXECUTE FUNCTION deferred_order_check();

-- Те же правила проверяются и при изменении связанных операций, списаний, назначений и простоев.
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['operation','material_usage','equipment_assignment','downtime'] LOOP
  EXECUTE format('CREATE TRIGGER parent_lock BEFORE INSERT OR UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION lock_parent_order()',t);
  EXECUTE format('CREATE CONSTRAINT TRIGGER order_integrity AFTER INSERT OR UPDATE OR DELETE ON %I DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION deferred_order_check()',t);
 END LOOP;
END $$;

-- При изменении найма, состава или периода бригады проверяем связанные назначения
-- сотрудников и наряды. Например, закрытие периода найма не должно оставить открытое участие.
CREATE FUNCTION membership_integrity() RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
DECLARE affected bigint[];
BEGIN
 IF TG_TABLE_NAME='crew' THEN
  IF TG_OP='DELETE' THEN affected:=ARRAY[OLD.id]; ELSE affected:=ARRAY[NEW.id]; END IF;
 ELSIF TG_TABLE_NAME='employee' THEN
  SELECT array_agg(DISTINCT crew_id) INTO affected FROM crew_membership
   WHERE employee_id=CASE WHEN TG_OP='DELETE' THEN OLD.id ELSE NEW.id END;
 ELSE
  IF TG_OP='INSERT' THEN affected:=ARRAY[NEW.crew_id];
  ELSIF TG_OP='DELETE' THEN affected:=ARRAY[OLD.crew_id];
  ELSE affected:=ARRAY[OLD.crew_id,NEW.crew_id]; END IF;
 END IF;
 IF EXISTS(SELECT 1 FROM crew_membership m JOIN employee e ON e.id=m.employee_id JOIN crew c ON c.id=m.crew_id
 WHERE m.crew_id=ANY(affected) AND
   (NOT tstzrange(e.employed_from,e.employed_to,'[)') @> tstzrange(m.valid_from,m.valid_to,'[)')
    OR NOT tstzrange(c.active_from,c.active_to,'[)') @> tstzrange(m.valid_from,m.valid_to,'[)'))) THEN
  RAISE EXCEPTION 'Участие вне периода деятельности сотрудника или бригады' USING ERRCODE='23514';
 END IF;
 PERFORM validate_order(id) FROM work_order WHERE crew_id=ANY(affected);
 RETURN NULL;
END $$;

-- Эти блокировки согласуют правку состава со стартом работ и изменением найма.
CREATE FUNCTION lock_membership_crew() RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
DECLARE previous_crew bigint; next_crew bigint; previous_employee bigint; next_employee bigint;
BEGIN
 IF TG_TABLE_NAME='employee' THEN
  PERFORM 1 FROM crew WHERE id IN (SELECT crew_id FROM crew_membership WHERE employee_id=OLD.id) ORDER BY id FOR UPDATE;
 ELSE
  -- Блокировка сотрудника защищает и первое участие, когда связанной бригады ещё нет.
  -- Сначала блокируем сотрудников в порядке id, затем бригады в порядке id.
  IF TG_OP<>'INSERT' THEN previous_employee:=OLD.employee_id; END IF;
  IF TG_OP<>'DELETE' THEN next_employee:=NEW.employee_id; END IF;
  PERFORM 1 FROM employee WHERE id IN (previous_employee,next_employee) ORDER BY id FOR SHARE;
  IF TG_OP<>'INSERT' THEN previous_crew:=OLD.crew_id; END IF;
  IF TG_OP<>'DELETE' THEN next_crew:=NEW.crew_id; END IF;
  PERFORM 1 FROM crew WHERE id IN (previous_crew,next_crew) ORDER BY id FOR UPDATE;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER membership_crew_lock BEFORE INSERT OR UPDATE OR DELETE ON crew_membership
 FOR EACH ROW EXECUTE FUNCTION lock_membership_crew();
CREATE TRIGGER employee_crew_lock BEFORE UPDATE OR DELETE ON employee
 FOR EACH ROW EXECUTE FUNCTION lock_membership_crew();

-- Исторические количества выражены в базовой единице. Её изменение исказило бы прошлые списания.
CREATE FUNCTION guard_material_unit() RETURNS trigger LANGUAGE plpgsql SET search_path TO operational, public AS $$
BEGIN
 IF NEW.unit IS DISTINCT FROM OLD.unit AND EXISTS(SELECT 1 FROM material_usage WHERE material_id=OLD.id) THEN
  RAISE EXCEPTION 'Нельзя менять базовую единицу материала с историей расхода' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER material_unit_history BEFORE UPDATE OF unit ON material
 FOR EACH ROW EXECUTE FUNCTION guard_material_unit();

-- Периоды найма, деятельности бригады и участия можно менять одной транзакцией.
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['crew_membership','crew','employee'] LOOP
  EXECUTE format('CREATE CONSTRAINT TRIGGER membership_period AFTER INSERT OR UPDATE OR DELETE ON %I DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION membership_integrity()',t);
 END LOOP;
END $$;
