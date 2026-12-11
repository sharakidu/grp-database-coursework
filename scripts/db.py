"""Локальный доступ через docker compose, без сторонних Python-пакетов."""
from contextlib import contextmanager
from pathlib import Path
from uuid import uuid4
import subprocess,os,re
ROOT=Path(__file__).resolve().parents[1]
DATABASE=os.environ.get('GRP_DATABASE','grp_course')
if not re.fullmatch(r'[a-z][a-z0-9_]*',DATABASE): raise ValueError('Некорректное имя учебной БД')

def start_postgres():
    subprocess.run(['docker','compose','up','-d','--wait'],cwd=ROOT,check=True)


def sql(query, *, tuples=False, check=True, pg_options=None, database=DATABASE):
    cmd=['docker','compose','exec','-T']
    if pg_options:
        cmd+=['-e',f'PGOPTIONS={pg_options}']
    cmd+=['db','psql','-X','-v','ON_ERROR_STOP=1','-U','grp_student','-d',database]
    if tuples: cmd+=['-A','-t']
    return subprocess.run(cmd,input=query,text=True,capture_output=True,cwd=ROOT,check=check)

def file(path):
    result=sql(Path(path).read_text())
    if result.stderr: print(result.stderr.strip())
    return result.stdout


@contextmanager
def temporary_database(purpose):
    name = f'grp_{purpose}_{uuid4().hex}'
    if not re.fullmatch(r'[a-z][a-z0-9_]{0,62}', name):
        raise ValueError('Некорректное имя временной базы')
    sql(f'CREATE DATABASE {name};', database='postgres')
    try:
        yield name
    finally:
        sql(f'DROP DATABASE {name};', database='postgres')
