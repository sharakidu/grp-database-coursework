-- Q5. Принятые работы дольше среднего по своему виду и состав бригады на начало работ.
WITH accepted_durations AS (
    -- 1. Находим длительность каждого принятого наряда в часах.
    SELECT
        number,
        work_type,
        crew_id,
        actual_start,
        extract(epoch FROM (actual_end - actual_start)) / 3600 AS hours
    FROM operational.work_order
    WHERE status = 'accepted'
), compared_orders AS (
    -- 2. Для работ в 2 и 4 часа окно припишет обеим строкам среднее 3 часа.
    -- GROUP BY дал бы одну строку на вид работ и потерял бы номера нарядов.
    SELECT d.*, avg(hours) OVER (PARTITION BY work_type) AS avg_hours
    FROM accepted_durations d
)
-- 3. После вычисления среднего оставляем только более долгие работы. В примере останется 4 часа.
SELECT
    d.number,
    d.work_type,
    round(d.hours, 2) AS duration_hours,
    round(d.avg_hours, 2) AS category_avg_hours,
    b.code,
    team.foreman,
    team.headcount
FROM compared_orders d
JOIN operational.crew b ON b.id = d.crew_id
-- LATERAL передаёт в функцию бригаду и дату старта именно из текущей строки.
JOIN LATERAL operational.crew_snapshot(d.crew_id, d.actual_start) team ON true
-- Сравнение идёт по исходным часам. Округление нужно только для вывода.
WHERE d.hours > d.avg_hours
ORDER BY d.hours - d.avg_hours DESC, d.number;
