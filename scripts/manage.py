#!/usr/bin/env python3
import argparse
import subprocess
import sys
from db import DATABASE,ROOT,file,start_postgres,temporary_database
from install import install

def main():
    p=argparse.ArgumentParser();p.add_argument('command',choices=['setup','queries','mart','verify']);p.add_argument('--reset',action='store_true');a=p.parse_args()
    if a.reset and a.command != 'setup':
        p.error('--reset применяется только к setup')
    if a.command=='setup':
        start_postgres()
        install(DATABASE, reset=a.reset)
        subprocess.run([sys.executable,str(ROOT/'scripts/export_results.py')],check=True)
        print('Учебная БД готова.')
    elif a.command=='verify':
        from verify import verify

        start_postgres()
        with temporary_database('verify') as database:
            manifest = install(database)
            verify(database, manifest)
    elif a.command=='mart':
        print(file(ROOT/'mart/03_load.sql'))
        print(file(ROOT/'mart/04_reconciliation.sql'))
    else:
        for p in sorted((ROOT/'queries').glob('q*.sql')): print('\n'+p.name+'\n'+file(p))

if __name__=='__main__':
    try: main()
    except (subprocess.CalledProcessError,RuntimeError) as e:
        print(getattr(e,'stderr',None) or str(e),file=sys.stderr);sys.exit(1)
