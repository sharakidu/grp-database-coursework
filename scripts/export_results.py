#!/usr/bin/env python3
import sys,subprocess,json
from db import ROOT,sql,DATABASE

out=ROOT/'outputs/query_results';out.mkdir(parents=True,exist_ok=True)
for path in sorted((ROOT/'queries').glob('q*.sql')):
    # CSV-вывод без изменения исходного запроса и его параметров psql.
    query='\\pset format csv\n'+path.read_text()
    result=sql(query).stdout
    result=result[result.find('\n')+1:]
    (out/(path.stem+'.csv')).write_text(result)
version=sql('SELECT version()',tuples=True).stdout.strip()
(ROOT/'outputs/environment.json').write_text(json.dumps({'postgres':version,'database':DATABASE,'synthetic':True},ensure_ascii=False,indent=2)+'\n')
print('Результаты запросов сохранены в outputs/query_results')
