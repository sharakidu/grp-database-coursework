"""Контрольные ответы и целостность учебной базы после чистой установки."""
import json
from decimal import Decimal
from functools import partial

from db import ROOT, sql


def require(condition, label):
    if not condition:
        raise RuntimeError(f'Проверка не пройдена. {label}')
    print(f'PASS {label}')


def check_queries(run_sql):
    fixture = (ROOT / 'checks/query_fixture.sql').read_text()
    queries = [
        path.read_text().strip().removesuffix(';').replace('operational.work_order', 'pg_temp.test_work_order')
        for path in sorted((ROOT / 'queries').glob('q*.sql'))
    ]
    # jsonb_agg выводит массив без переносов между строками результата.
    def as_array(query):
        return f"SELECT coalesce(jsonb_agg(t), '[]'::jsonb) FROM ({query}) t;"

    q1, q2, q3, q4, q5 = map(as_array, queries)
    alternative = (ROOT / 'queries/alternatives/q2_available_resources.sql').read_text().strip().removesuffix(';')
    alternative = alternative.replace('operational.work_order', 'pg_temp.test_work_order')
    statements = [
        'BEGIN;', fixture, "SET LOCAL grp.as_of = '2027-02-03 00:00+05';",
        "SET LOCAL grp.period_from = '2027-02-01 03:00+05';", "SET LOCAL grp.period_to = '2027-02-01 21:00+05';",
        q1, q2, q3, q4, q5,
        "SET LOCAL grp.period_from = '2027-02-01 02:00+05';", q2,
        as_array(alternative),
        "SET LOCAL grp.period_to = '2027-02-01 01:00+05';", q2,
        "SET LOCAL grp.as_of = '2027-02-01 01:30+05';", q1, 'ROLLBACK;',
    ]
    responses = run_sql('\n'.join(statements), tuples=True).stdout.splitlines()
    delays, free, utilization, materials, durations, busy, alternate_busy, reversed_period, early = [
        json.loads(line) for line in responses if line.startswith('[')
    ]
    require({row['number']: row['delay_hours'] for row in delays} == {'FIX-A': 1, 'FIX-B': 0}, 'Q1. Исходный срок и задержка')
    require({row['number']: row['delay_hours'] for row in early} == {'FIX-A': 0.5, 'FIX-B': 0},
            'Q1. Не считаем просрочку за пределами выбранной даты')
    resources = {('crew', -1), ('equipment', -1)}
    require(resources <= {(row['resource_type'], row['id']) for row in free}, 'Q2. Стыкующиеся интервалы разрешены')
    require(not resources & {(row['resource_type'], row['id']) for row in busy}, 'Q2. Факт учитывается после снятия резерва')
    require(busy == alternate_busy and not reversed_period, 'Q2. Обе реализации совпадают, обратный интервал пуст')
    months = {row['month_start']: row for row in utilization if row['code'] == 'TEST-C'}
    require(
        (months['2027-01-01']['occupied_hours'], months['2027-01-01']['downtime_hours'],
         months['2027-02-01']['occupied_hours'], months['2027-02-01']['downtime_pct_of_execution']) == (3, .5, 7, 12.5),
        'Q3. Занятость и простой на границе месяца',
    )
    require(any(row['number'] == 'FIX-A' and row['quantity'] == 5 and row['material_cost_rub'] == 56
                for row in materials), 'Q4. Стоимость списаний с разными ценами')
    require(len(durations) == 1 and durations[0]['number'] == 'FIX-A' and
            durations[0]['category_avg_hours'] == 3 and durations[0]['headcount'] == 1,
            'Q5. Средняя длительность и исторический состав')


def verify(database, manifest):
    run_sql = partial(sql, database=database)
    counts = ' UNION ALL '.join(
        f"SELECT '{table}',count(*) FROM operational.{table}" for table in manifest['rows']
    )
    actual = dict(line.split('|') for line in run_sql(counts, tuples=True).stdout.splitlines())
    require({table: int(count) for table, count in actual.items()} == manifest['rows'], 'Состав и объём исходных данных')
    wrong_ids = run_sql('''
        SELECT c.table_schema, c.table_name, c.column_name, c.data_type
        FROM information_schema.columns c
        JOIN information_schema.tables t USING (table_schema, table_name)
        WHERE c.table_schema IN ('operational', 'mart') AND t.table_type = 'BASE TABLE'
          AND (c.column_name ~ '(^|_)id$' OR c.column_name = 'crew_key')
          AND c.data_type <> 'smallint';
    ''', tuples=True).stdout.strip()
    require(not wrong_ids, 'Идентификаторы таблиц operational и mart имеют тип smallint'
            + (f'\nНесовпадения\n{wrong_ids}' if wrong_ids else ''))
    annotations = run_sql("""
        SELECT count(*)
        FROM pg_constraint
        WHERE conrelid = 'operational.work_order'::regclass
          AND conname IN ('work_order_status_check', 'work_order_reservation', 'work_order_state', 'work_order_periods',
                          'work_order_acceptance', 'crew_calendar')
          AND obj_description(oid, 'pg_constraint') IS NOT NULL;
    """, tuples=True).stdout.strip()
    require(annotations == '6', 'Пункт 5. Все пять проверок и календарь наряда снабжены пояснениями')
    check_queries(run_sql)
    # Документы защиты должны исполняться целиком на чистой базе.
    for demo in ('preflight', 'defense', 'normalization', 'order_checks', 'scd2', 'explain'):
        run_sql((ROOT / f'docs/{demo}.sql').read_text())
        print(f'PASS Сценарий {demo}.sql')
    function = run_sql("""
        SELECT round(operational.crew_utilization(1, '2025-01-01+05', '2025-02-01+05', '2026-11-03 12:00+05'), 6),
               operational.crew_utilization(NULL, '2025-01-01+05', '2025-02-01+05', '2026-11-03 12:00+05') IS NULL,
               operational.crew_utilization(1, '2024-01-01+05', '2024-02-01+05', '2026-11-03 12:00+05') IS NULL;
    """, tuples=True).stdout.strip()
    require(function == '0.165972|t|t', 'Функция. Занятость, NULL и отсутствие фонда')
    extras = run_sql("""
        SELECT indexrelid::regclass FROM pg_index i
        JOIN pg_class t ON t.oid = i.indrelid
        WHERE t.relnamespace IN ('operational'::regnamespace, 'mart'::regnamespace)
          AND NOT EXISTS (SELECT FROM pg_constraint c WHERE c.conindid = i.indexrelid
                          AND c.contype IN ('p', 'u', 'x'));
    """, tuples=True).stdout.strip()
    require(not extras, 'Индексы. В основной схеме остались только PK, UNIQUE и EXCLUDE')
    matches = run_sql((ROOT / 'mart/04_reconciliation.sql').read_text(), tuples=True).stdout.splitlines()
    require(len(matches) == 2 and all(Decimal(source) == Decimal(loaded)
                                      for _, source, loaded in (row.split('|') for row in matches)),
            'Витрина. Количество фактов и стоимость сверены с источником')
    fact_diffs = run_sql('''
        WITH accepted AS (SELECT id FROM operational.work_order WHERE status='accepted'),
             facts AS (SELECT work_order_id AS id FROM mart.fact_work_order)
        SELECT count(*) FROM ((TABLE accepted EXCEPT TABLE facts) UNION ALL (TABLE facts EXCEPT TABLE accepted)) d;
    ''', tuples=True).stdout.strip()
    require(fact_diffs == '0', 'Повторный setup восстанавливает точный набор принятых нарядов')
    versions = run_sql('''
        SELECT count(*) FROM mart.fact_work_order f JOIN mart.dim_crew c USING (crew_key)
        JOIN operational.work_order w ON w.id=f.work_order_id
        WHERE f.well_id<>w.well_id OR c.crew_id<>w.crew_id OR NOT (tstzrange(c.valid_from,c.valid_to,'[)') @> w.actual_start);
    ''', tuples=True).stdout.strip()
    require(versions == '0', 'SCD-2. Версия соответствует бригаде и началу наряда')
    current_version_diffs = run_sql('''
        SELECT c.id
        FROM operational.crew c
        LEFT JOIN mart.dim_crew d ON d.crew_id = c.id AND d.is_current
        GROUP BY c.id, c.active_to
        HAVING count(d.crew_key) <> CASE
            WHEN coalesce(c.active_to, 'infinity'::timestamptz) = 'infinity'::timestamptz THEN 1
            ELSE 0
        END;
    ''', tuples=True).stdout.strip()
    require(not current_version_diffs, 'SCD-2. Одна текущая версия для открытой бригады')
    for assignment, status, constraint in (
        ("acceptance_number = ' '", 'accepted', 'work_order_acceptance'),
        ('reserved_end = NULL', 'planned', 'work_order_reservation'),
        ('crew_id = NULL', 'planned', 'work_order_state'),
        ("status = 'in_progress'", 'completed', 'work_order_state'),
        ("status = 'planned'", 'completed', 'work_order_state'),
        ('occupied_start = NULL', 'accepted', 'work_order_periods'),
        ('actual_start = NULL', 'in_progress', 'Нельзя стереть начало работы'),
    ):
        invalid_order = run_sql(f"""
            BEGIN;
            UPDATE operational.work_order SET {assignment}
            WHERE id = (SELECT min(id) FROM operational.work_order WHERE status = '{status}');
            ROLLBACK;
        """, check=False)
        require(invalid_order.returncode != 0 and constraint in invalid_order.stderr,
                f'Наряд. Срабатывает {constraint}')
    collision = run_sql(r'''
        \set VERBOSITY verbose
        BEGIN;
        INSERT INTO operational.equipment_assignment
          (work_order_id,equipment_id,reserved_start,reserved_end,actual_start,actual_end,hourly_rate)
        SELECT work_order_id,equipment_id,reserved_start,reserved_end,actual_start,actual_end,hourly_rate
        FROM operational.equipment_assignment WHERE actual_start IS NOT NULL LIMIT 1;
        ROLLBACK;
    ''', check=False)
    require(collision.returncode != 0 and '23P01' in collision.stderr and 'equipment_calendar' in collision.stderr,
            'Календарь. База отклоняет двойное назначение техники')
