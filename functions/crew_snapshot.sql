-- Численность и бригадир на заданный момент для Q5 и исторических версий витрины.
CREATE OR REPLACE FUNCTION operational.crew_snapshot(p_crew_id bigint, p_at timestamptz)
RETURNS TABLE (headcount bigint, foreman_id bigint, foreman text)
LANGUAGE sql STABLE AS $$
    SELECT
        count(*),
        -- Ограничение на участие допускает одного бригадира на дату. MAX возвращает его ID и имя.
        (max(e.id) FILTER (WHERE m.role = 'foreman'))::bigint,
        max(e.full_name) FILTER (WHERE m.role = 'foreman')
    FROM operational.crew_membership m
    JOIN operational.employee e ON e.id = m.employee_id
    -- Считаем сотрудников, чей интервал участия содержит момент p_at.
    WHERE m.crew_id = p_crew_id
      AND tstzrange(m.valid_from, m.valid_to, '[)') @> p_at
$$;
