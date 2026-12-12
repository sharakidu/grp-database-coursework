#!/usr/bin/env python3
"""Выгрузка пяти отчётов в CSV с заголовками, без служебных сообщений psql."""
import json

from db import DATABASE, ROOT, sql


def export_results():
    out = ROOT / 'outputs/query_results'
    out.mkdir(parents=True, exist_ok=True)
    for path in sorted((ROOT / 'queries').glob('q*.sql')):
        result = sql(path.read_text(), csv=True)
        (out / path.with_suffix('.csv').name).write_text(result.stdout)

    version = sql('SELECT version()', tuples=True).stdout.strip()
    environment = {'postgres': version, 'database': DATABASE, 'synthetic': True}
    (out.parent / 'environment.json').write_text(json.dumps(environment, ensure_ascii=False, indent=2) + '\n')
    print('Результаты запросов сохранены в outputs/query_results')


if __name__ == '__main__':
    export_results()
