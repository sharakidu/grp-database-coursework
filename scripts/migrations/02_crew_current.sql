-- Открытые версии получают явную верхнюю границу. Ключи версий и ссылки фактов сохраняются.
UPDATE mart.dim_crew
SET valid_to = 'infinity'::timestamptz
WHERE valid_to IS NULL;

ALTER TABLE mart.dim_crew
    ALTER COLUMN valid_to SET NOT NULL,
    ADD COLUMN is_current boolean
        GENERATED ALWAYS AS (valid_to = 'infinity'::timestamptz) STORED NOT NULL;
