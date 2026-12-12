-- Четыре вопроса к одной строке наряда. Примеры ошибок можно запустить в docs/order_checks.sql.
-- CHECK пропускает NULL. Там, где сравнение дат обязано дать ответ «да», добавляем IS TRUE.
ALTER TABLE operational.work_order

    -- 1. Правильно ли задан резерв? Допустимы две пустые даты или период с началом и концом.
    ADD CONSTRAINT work_order_reservation CHECK (
        (reserved_start IS NULL AND reserved_end IS NULL)
        OR (reserved_start < reserved_end) IS TRUE
    ),

    -- 2. Какие поля нужны на этом этапе? Например, для planned уже нужны бригада и резерв.
    ADD CONSTRAINT work_order_state CHECK (
        CASE
            WHEN status = 'planned' THEN
                crew_id IS NOT NULL AND reserved_start IS NOT NULL AND actual_start IS NULL
            WHEN status IN ('in_progress', 'paused') THEN
                actual_start IS NOT NULL AND actual_end IS NULL
            WHEN status IN ('completed', 'terminated', 'accepted') THEN actual_end IS NOT NULL
            ELSE actual_start IS NULL  -- Новая, согласованная или отменённая заявка.
        END
    ),

    -- 3. Помещаются ли работы во время занятости бригады?
    ADD CONSTRAINT work_order_periods CHECK (
        CASE
            -- До старта возможна подготовка. Если она закончилась, проверяем порядок дат.
            WHEN actual_start IS NULL THEN
                actual_end IS NULL AND (occupied_end IS NULL OR occupied_start < occupied_end)
            -- Пока работы идут, бригада остаётся занятой.
            WHEN actual_end IS NULL THEN
                crew_id IS NOT NULL AND occupied_start <= actual_start AND occupied_end IS NULL
            -- Завершённый выезд читаем слева направо по времени.
            ELSE
                crew_id IS NOT NULL
                AND occupied_start <= actual_start
                AND actual_start < actual_end
                AND actual_end <= occupied_end
        END IS TRUE
    ),

    -- 4. Можно ли принять наряд? Нужны завершённые работы, исходный срок, акт и проверенный расход.
    ADD CONSTRAINT work_order_acceptance CHECK (
        CASE WHEN status = 'accepted' THEN
            baseline_end IS NOT NULL
            AND accepted_at IS NOT NULL AND accepted_at >= actual_end
            AND acceptance_number IS NOT NULL AND btrim(acceptance_number) <> ''
            AND material_confirmed
        ELSE
            -- До приёмки дата и номер акта остаются пустыми.
            accepted_at IS NULL AND acceptance_number IS NULL
        END
    );
