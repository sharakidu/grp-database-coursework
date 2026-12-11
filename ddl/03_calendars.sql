-- Открытый факт имеет приоритет над резервом, в том числе когда резерв уже снят.
CREATE OR REPLACE FUNCTION operational.effective_calendar_period(
 fact_start timestamptz, fact_end timestamptz,
 reserve_start timestamptz, reserve_end timestamptz, reserve_active boolean
) RETURNS tstzrange LANGUAGE sql IMMUTABLE AS $$
 SELECT CASE
   WHEN fact_start IS NOT NULL THEN tstzrange(fact_start,fact_end,'[)')
   WHEN reserve_active THEN tstzrange(reserve_start,reserve_end,'[)')
 END
$$;

-- По умолчанию конфликт обнаруживается сразу. Проверку можно отложить в транзакции.
ALTER TABLE operational.work_order ADD CONSTRAINT crew_calendar EXCLUDE USING gist (
 crew_id WITH =,
 operational.effective_calendar_period(occupied_start,occupied_end,reserved_start,reserved_end,status='planned') WITH &&
) WHERE (crew_id IS NOT NULL AND (occupied_start IS NOT NULL OR status='planned'))
  DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE operational.equipment_assignment ADD CONSTRAINT equipment_calendar EXCLUDE USING gist (
 equipment_id WITH =,
 operational.effective_calendar_period(actual_start,actual_end,reserved_start,reserved_end,NOT released) WITH &&
) WHERE (actual_start IS NOT NULL OR NOT released)
  DEFERRABLE INITIALLY IMMEDIATE;
