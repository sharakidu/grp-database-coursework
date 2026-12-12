#!/usr/bin/env python3
"""Команды для установки и проверки учебной базы."""
import argparse
import subprocess
import sys

from db import DATABASE, ROOT, file, sql, start_postgres, temporary_database
from export_results import export_results
from install import install
from verify import verify


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=['setup', 'queries', 'mart', 'verify'])
    parser.add_argument('--reset', action='store_true', help='Пересоздать обе учебные схемы')
    args = parser.parse_args()
    if args.reset and args.command != 'setup':
        parser.error('--reset применяется только к setup')

    if args.command in ('setup', 'verify'):
        start_postgres()

    if args.command == 'setup':
        install(DATABASE, reset=args.reset)
        export_results()
        print(f'Учебная БД {DATABASE} готова.')
    elif args.command == 'verify':
        with temporary_database('verify') as database:
            manifest = install(database)
            # Имитируем отставание витрины только в одноразовой базе.
            sql('DELETE FROM mart.fact_work_order WHERE work_order_id = '
                '(SELECT min(work_order_id) FROM mart.fact_work_order);', database=database)
            install(database)
            verify(database, manifest)
    elif args.command == 'mart':
        print(file(ROOT / 'mart/03_load.sql'))
        print(file(ROOT / 'mart/04_reconciliation.sql'))
    else:
        for path in sorted((ROOT / 'queries').glob('q*.sql')):
            print(path.name, file(path), sep='\n')


if __name__ == '__main__':
    try:
        main()
    except (subprocess.CalledProcessError, RuntimeError) as error:
        sys.exit(getattr(error, 'stderr', None) or str(error))
