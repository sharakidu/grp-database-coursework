"""Локальный доступ через docker compose, без сторонних Python-пакетов."""
from pathlib import Path
import subprocess,os,re
ROOT=Path(__file__).resolve().parents[1]
DATABASE=os.environ.get('GRP_DATABASE','grp_course')
if not re.fullmatch(r'[a-z][a-z0-9_]*',DATABASE): raise ValueError('Некорректное имя учебной БД')

def sql(query, *, tuples=False, check=True):
    cmd=['docker','compose','exec','-T','db','psql','-X','-v','ON_ERROR_STOP=1','-U','grp_student','-d',DATABASE]
    if tuples: cmd+=['-A','-t']
    return subprocess.run(cmd,input=query,text=True,capture_output=True,cwd=ROOT,check=check)

def file(path):
    result=sql(Path(path).read_text())
    if result.stderr: print(result.stderr.strip())
    return result.stdout
