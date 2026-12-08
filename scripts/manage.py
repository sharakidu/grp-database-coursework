#!/usr/bin/env python3
import argparse
import subprocess
import sys
from db import ROOT,sql,file

def main():
    p=argparse.ArgumentParser();p.add_argument('command',choices=['setup','queries','mart']);p.add_argument('--reset',action='store_true');a=p.parse_args()
    if a.command=='setup':
        subprocess.run(['docker','compose','up','-d','--wait'],cwd=ROOT,check=True)
        exists=sql("SELECT EXISTS(SELECT 1 FROM pg_namespace WHERE nspname IN ('operational','mart'))",tuples=True).stdout.strip()=='t'
        if exists and not a.reset:
            sys.exit('Учебная схема уже существует. Для её пересоздания используйте --reset. Другие схемы не затрагиваются.')
        if exists:
            sql('DROP SCHEMA IF EXISTS mart CASCADE; DROP SCHEMA IF EXISTS operational CASCADE;')
        for p in sorted((ROOT/'ddl').glob('*.sql')): print('DDL:',p.name);file(p)
        subprocess.run([sys.executable,str(ROOT/'data/generate.py')],check=True)
        print('Загрузка синтетических данных');file(ROOT/'data/generated/seed.sql')
        for p in sorted((ROOT/'functions').glob('*.sql')): file(p)
        for p in sorted((ROOT/'mart').glob('*.sql')): file(p)
        for p in sorted((ROOT/'indexes').glob('create*.sql')): file(p)
        subprocess.run([sys.executable,str(ROOT/'scripts/export_results.py')],check=True)
        print('Учебная БД готова.')
    elif a.command=='mart':
        print(file(ROOT/'mart/03_load.sql'))
        print(file(ROOT/'mart/04_reconciliation.sql'))
        print(file(ROOT/'mart/05_well_quarterly.sql'))
    else:
        for p in sorted((ROOT/'queries').glob('q*.sql')): print('\n'+p.name+'\n'+file(p))

if __name__=='__main__':
    try: main()
    except subprocess.CalledProcessError as e:
        print(e.stderr or str(e),file=sys.stderr);sys.exit(1)
