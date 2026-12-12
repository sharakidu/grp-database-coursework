"""Локальный доступ через docker compose, без сторонних Python-пакетов."""
import os
import re
import subprocess
from contextlib import contextmanager
from pathlib import Path
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
DATABASE = os.environ.get('GRP_DATABASE', 'grp_course')


def check_name(name):
    if not re.fullmatch(r'[a-z][a-z0-9_]{0,62}', name):
        raise ValueError('Некорректное имя учебной БД')


def start_postgres():
    subprocess.run(['docker', 'compose', 'up', '-d', '--wait'], cwd=ROOT, check=True)


def sql(query, *, tuples=False, csv=False, check=True, pg_options=None, database=DATABASE):
    check_name(database)
    cmd = ['docker', 'compose', 'exec', '-T']
    if pg_options:
        cmd.extend(['-e', f'PGOPTIONS={pg_options}'])
    cmd.extend(['db', 'psql', '-X', '-v', 'ON_ERROR_STOP=1', '-U', 'grp_student', '-d', database])
    if tuples:
        cmd.extend(['-A', '-t'])
    if csv:
        cmd.append('--csv')
    return subprocess.run(cmd, input=query, text=True, capture_output=True, cwd=ROOT, check=check)


def file(path):
    result = sql(Path(path).read_text())
    if result.stderr:
        print(result.stderr.strip())
    return result.stdout


@contextmanager
def temporary_database(purpose):
    name = f'grp_{purpose}_{uuid4().hex}'
    check_name(name)
    sql(f'CREATE DATABASE {name};', database='postgres')
    try:
        yield name
    finally:
        sql(f'DROP DATABASE {name};', database='postgres')
