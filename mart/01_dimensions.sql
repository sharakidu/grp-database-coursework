-- Один источник, одна строка на скважину. Достаточно ключа из operational.well.
CREATE TABLE IF NOT EXISTS mart.dim_well (
 well_id smallint PRIMARY KEY,
 code text NOT NULL,
 field_name text NOT NULL,
 pad_number text NOT NULL,
 well_number text NOT NULL
);
-- Измерение даты позволяет группировать факты по дню, месяцу и году приёмки.
CREATE TABLE IF NOT EXISTS mart.dim_date (
 date_key date PRIMARY KEY,
 year smallint NOT NULL,
 month smallint NOT NULL,
 day smallint NOT NULL
);
-- SCD-2 хранит несколько версий одной бригады. Новый ключ crew_key соответствует новому периоду
-- с изменившейся численностью или бригадиром. Факт ссылается на версию на начало работ.
CREATE TABLE IF NOT EXISTS mart.dim_crew (
 crew_key smallint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- У каждой версии свой ключ.
 crew_id smallint NOT NULL,          -- При смене бригадира ID бригады остаётся тем же.
 code text NOT NULL,
 foreman_employee_id smallint,
 foreman_name text,
 headcount integer NOT NULL,
 -- Загрузка строит соседние интервалы из упорядоченных дат изменений.
 valid_from timestamptz NOT NULL,
 valid_to timestamptz NOT NULL,
 -- PostgreSQL вычисляет флаг по верхней границе. Для открытой версии она равна infinity.
 is_current boolean GENERATED ALWAYS AS (valid_to = 'infinity'::timestamptz) STORED NOT NULL
);
