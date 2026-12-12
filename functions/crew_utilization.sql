-- Возвращает календарную занятость бригады как долю от 0 до 1.
-- STRICT сразу возвращает NULL, если хотя бы один аргумент пуст.
CREATE OR REPLACE FUNCTION operational.crew_utilization(
    p_crew_id bigint,
    p_from timestamptz,
    p_to timestamptz,
    p_as_of timestamptz
) RETURNS numeric LANGUAGE plpgsql STABLE STRICT AS $$
DECLARE
    available_from timestamptz;
    available_to timestamptz;
    available_seconds numeric;
    occupied_seconds numeric;
BEGIN
    IF NOT isfinite(p_from) OR NOT isfinite(p_to) OR NOT isfinite(p_as_of) THEN
        RAISE EXCEPTION 'Границы периода и дата среза должны быть конечными'
            USING ERRCODE = '22023';
    END IF;
    IF p_to <= p_from THEN
        RAISE EXCEPTION 'Конец периода должен быть позже начала' USING ERRCODE = '22023';
    END IF;

    -- LEAST в PostgreSQL пропускает NULL, поэтому незакрытая бригада ограничена датой среза.
    SELECT greatest(p_from, active_from), least(p_to, active_to, p_as_of)
    INTO available_from, available_to
    FROM operational.crew
    WHERE id = p_crew_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Неизвестная бригада %', p_crew_id USING ERRCODE = '22023';
    END IF;

    available_seconds := extract(epoch FROM (available_to - available_from));
    IF available_seconds <= 0 THEN
        RETURN NULL;
    END IF;

    -- Суммируем только фактическую занятость внутри фонда, включая подготовку и завершение выезда.
    -- Если у наряда ещё нет окончания, обрезаем его по верхней границе фонда.
    SELECT coalesce(sum(extract(epoch FROM (
        least(w.occupied_end, available_to)
        - greatest(w.occupied_start, available_from)
    ))), 0)
    INTO occupied_seconds
    FROM operational.work_order w
    WHERE w.crew_id = p_crew_id
      AND w.occupied_start < available_to
      AND (w.occupied_end IS NULL OR w.occupied_end > available_from);

    RETURN occupied_seconds / available_seconds;
END $$;

COMMENT ON FUNCTION operational.crew_utilization(bigint, timestamptz, timestamptz, timestamptz)
    IS 'Доля времени, когда бригада была занята до даты среза. Если доступного времени нет, результат NULL.';
