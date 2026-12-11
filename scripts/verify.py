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
    q1, q2, q3, q4, q5 = (f"SELECT coalesce(json_agg(t), '[]'::json)::text FROM ({query}) t;" for query in queries)
    alternative = (ROOT / 'queries/alternatives/q2_available_resources.sql').read_text().strip().removesuffix(';')
    alternative = alternative.replace('operational.work_order', 'pg_temp.test_work_order')
    statements = [
        'BEGIN;', fixture, "SET LOCAL grp.as_of = '2027-02-03 00:00+05';",
        "SET LOCAL grp.period_from = '2027-02-01 03:00+05';", "SET LOCAL grp.period_to = '2027-02-01 21:00+05';",
        q1, q2, q3, q4, q5,
        "SET LOCAL grp.period_from = '2027-02-01 02:00+05';", q2,
        f"SELECT coalesce(json_agg(t), '[]'::json)::text FROM ({alternative}) t;",
        "SET LOCAL grp.period_to = '2027-02-01 01:00+05';", q2, 'ROLLBACK;',
    ]
    responses = run_sql('\n'.join(statements), tuples=True).stdout.splitlines()
    delays, free, utilization, materials, durations, busy, alternate_busy, reversed_period = [
        json.loads(line) for line in responses if line.startswith('[')
    ]
    require({row['number']: row['delay_hours'] for row in delays} == {'FIX-A': 1, 'FIX-B': 0}, 'Q1. Исходный срок и задержка')
    resources = {('crew', 920001), ('equipment', 920001)}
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
    check_queries(run_sql)
    matches = run_sql((ROOT / 'mart/04_reconciliation.sql').read_text(), tuples=True).stdout.splitlines()
    require(len(matches) == 2 and all(Decimal(source) == Decimal(loaded)
                                      for _, source, loaded in (row.split('|') for row in matches)),
            'Витрина. Количество фактов и стоимость сверены с источником')
    fact_diffs = run_sql('''
        WITH accepted AS (SELECT id FROM operational.work_order WHERE status='accepted'),
             facts AS (SELECT work_order_id AS id FROM mart.fact_work_order)
        SELECT count(*) FROM ((TABLE accepted EXCEPT TABLE facts) UNION ALL (TABLE facts EXCEPT TABLE accepted)) d;
    ''', tuples=True).stdout.strip()
    require(fact_diffs == '0', 'Витрина. Точный набор принятых нарядов')
    versions = run_sql('''
        SELECT count(*) FROM mart.fact_work_order f JOIN mart.dim_crew c USING (crew_key)
        JOIN operational.work_order w ON w.id=f.work_order_id
        WHERE c.crew_id<>w.crew_id OR NOT (tstzrange(c.valid_from,c.valid_to,'[)') @> w.actual_start);
    ''', tuples=True).stdout.strip()
    require(versions == '0', 'SCD-2. Версия соответствует бригаде и началу наряда')
    collision = run_sql('''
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
