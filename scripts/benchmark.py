#!/usr/bin/env python3
"""Измерения трёх индексов на отдельной учебной базе."""
from datetime import datetime
from functools import partial
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import json
import re
import statistics
import subprocess
import sys

from db import ROOT, sql, start_postgres, temporary_database
from install import install

REPEATS = 9
INDEX_SQL = ROOT / 'indexes/create_indexes.sql'


def fingerprint(run_sql, query):
    result = run_sql(query, tuples=True).stdout
    return hashlib.sha256('\n'.join(sorted(result.splitlines())).encode()).hexdigest()


def measure(run_sql, directory, query, label):
    explain = 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' + query
    run_sql(explain, tuples=True)
    plans = [json.loads(run_sql(explain, tuples=True).stdout)[0] for _ in range(REPEATS)]
    times = [plan['Execution Time'] for plan in plans]
    median = statistics.median(times)
    representative = min(plans, key=lambda plan: abs(plan['Execution Time'] - median))
    filename = label + '.json'
    (directory / filename).write_text(json.dumps(representative, ensure_ascii=False, indent=2) + '\n')
    return {'median_ms': median, 'samples_ms': times, 'plan': representative['Plan']['Node Type'],
            'representative_file': filename}


def run_benchmark(database, output, config):
    run_sql = partial(sql, database=database)
    as_of = datetime.fromisoformat(config['as_of']).isoformat()
    business_sql = partial(run_sql, pg_options=f'-c grp.as_of={as_of}')
    result = run_sql('''
        SELECT crew_id FROM operational.work_order
        WHERE status='planned' AND reserved_start>='2026-12-01+05' AND reserved_start<'2027-01-01+05'
        GROUP BY crew_id ORDER BY count(*) DESC,crew_id LIMIT 1
    ''', tuples=True).stdout.strip()
    if not result:
        raise RuntimeError('Нет планов для контрольной выборки активного графика')
    active_crew = int(result)
    cases = {
        'ix_operation_time': ('SELECT id,work_order_id FROM operational.operation WHERE actual_start',
                              '2026-10-15', '2026-10-16'),
        'ix_active_schedule': (f"SELECT number FROM operational.work_order WHERE crew_id={active_crew} "
                               "AND status IN ('planned','in_progress','paused') AND reserved_start",
                               '2026-12-01', '2027-01-01'),
        'ix_usage_time_brin': ('SELECT sum(quantity*unit_price) FROM operational.material_usage WHERE recorded_at',
                               '2026-10-15', '2026-10-16'),
    }
    index_sql = INDEX_SQL.read_text()
    definitions = {name: definition for definition, name in
                   re.findall(r'(CREATE INDEX IF NOT EXISTS (\w+)\b[^;]+;)', index_sql)}
    if definitions.keys() != cases.keys():
        raise RuntimeError('Список индексов в эксперименте не совпадает с DDL')
    drop = 'DROP INDEX IF EXISTS ' + ','.join('operational.' + name for name in cases) + '; ANALYZE;'
    run_sql(drop)
    business = []
    for path in sorted((ROOT / 'queries').glob('q*.sql')):
        name, query = path.stem, path.read_text()
        business.append({'query_name': name, 'query': query, 'fingerprint_before': fingerprint(business_sql, query),
                         'before': measure(business_sql, output, query, name + '_before')})

    summary = []
    for name, (prefix, narrow_start, narrow_end) in cases.items():
        column = prefix.rsplit(' ', 1)[-1]
        for variant, start, end in (('narrow', narrow_start, narrow_end), ('wide', '2025-01-01', '2027-01-01')):
            query = f"{prefix}>='{start}+05' AND {column}<'{end}+05'"
            label = name if variant == 'narrow' else name + '_wide'
            run_sql(drop)
            expected = fingerprint(run_sql, query)
            before = measure(run_sql, output, query, label + '_before')
            run_sql(definitions[name] + 'ANALYZE;')
            after = measure(run_sql, output, query, label + '_after')
            if fingerprint(run_sql, query) != expected:
                raise RuntimeError(f'Ответ запроса с индексом {name} изменился')
            index_bytes = int(run_sql(f"SELECT pg_relation_size('operational.{name}')", tuples=True).stdout)
            summary.append({'index': name, 'variant': variant, 'query': query, 'index_bytes': index_bytes,
                            'runs': {'before': before, 'after': after}, 'same_result': True})

    # Служебная таблица находится в одноразовой базе и удаляется вместе с ней.
    run_sql('CREATE SCHEMA benchmark_scratch; '
            'CREATE TABLE benchmark_scratch.usage AS '
            'SELECT * FROM operational.material_usage ORDER BY md5(id::text); ANALYZE benchmark_scratch.usage;')
    query = ("SELECT sum(quantity*unit_price) FROM benchmark_scratch.usage "
             "WHERE recorded_at>='2026-10-15+05' AND recorded_at<'2026-10-16+05'")
    expected = fingerprint(run_sql, query)
    before = measure(run_sql, output, query, 'brin_unordered_before')
    run_sql('CREATE INDEX brin_unordered ON benchmark_scratch.usage USING brin(recorded_at) WITH(pages_per_range=2); '
            'ANALYZE benchmark_scratch.usage;')
    after = measure(run_sql, output, query, 'brin_unordered_after')
    if fingerprint(run_sql, query) != expected:
        raise RuntimeError('Ответ запроса на перемешанных данных изменился')
    control = {'physical_order': 'md5(id)', 'query': query, 'before': before, 'after': after, 'same_result': True}

    run_sql(index_sql)
    for case in business:
        case['after'] = measure(business_sql, output, case['query'], case['query_name'] + '_after')
        case['same_result'] = fingerprint(business_sql, case['query']) == case.pop('fingerprint_before')
        if not case['same_result']:
            raise RuntimeError(f"Ответ {case['query_name']} изменился после создания индексов")
    environment = {'database': database, 'version': run_sql('SELECT version()', tuples=True).stdout.strip(),
                   'measured_repeats': REPEATS, 'warmups': 1, 'cache': 'прогретая', 'config': config}
    environment['relations'] = json.loads(run_sql('''
        SELECT json_agg(t) FROM (
            SELECT relname,pg_relation_size(oid) AS bytes FROM pg_class
            WHERE oid IN ('operational.operation'::regclass, 'operational.work_order'::regclass,
                          'operational.material_usage'::regclass)
        ) t
    ''', tuples=True).stdout)
    for filename, value in [('summary.json', summary), ('business_queries.json', business),
                            ('brin_order_control.json', control), ('environment.json', environment)]:
        (output / filename).write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n')


def main():
    start_postgres()
    runs = ROOT / 'outputs/benchmarks'
    runs.mkdir(parents=True, exist_ok=True)
    with temporary_database('bench') as database, TemporaryDirectory(dir=runs, prefix='.pending-') as staged:
        directory = Path(staged)
        manifest = install(database)
        run_benchmark(database, directory, manifest['config'])
        destination = runs / database
        directory.rename(destination)
    print(destination.relative_to(ROOT))


if __name__ == '__main__':
    try:
        main()
    except (subprocess.CalledProcessError, RuntimeError) as error:
        print(getattr(error, 'stderr', None) or str(error), file=sys.stderr)
        sys.exit(1)
