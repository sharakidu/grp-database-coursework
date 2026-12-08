#!/usr/bin/env python3
"""Индексы: две селективности, бизнес-запросы и контроль порядка BRIN."""
from db import ROOT,sql,file,DATABASE
import json,statistics,hashlib

OUT=ROOT/'indexes/results';OUT.mkdir(parents=True,exist_ok=True)
REPEATS=9
NAMES=['ix_operation_time','ix_active_schedule','ix_usage_time_brin']
QUERIES=[
 ["SELECT id,work_order_id FROM operational.operation WHERE actual_start>='2026-10-15+05' AND actual_start<'2026-10-16+05'", "SELECT id,work_order_id FROM operational.operation WHERE actual_start>='2025-01-01+05' AND actual_start<'2027-01-01+05'"],
 ["SELECT number FROM operational.work_order WHERE crew_id=3 AND status IN ('planned','in_progress','paused') AND reserved_start>='2026-12-01+05' AND reserved_start<'2027-01-01+05'", "SELECT number FROM operational.work_order WHERE crew_id=3 AND status IN ('planned','in_progress','paused') AND reserved_start>='2025-01-01+05' AND reserved_start<'2027-01-01+05'"],
 ["SELECT sum(quantity*unit_price) FROM operational.material_usage WHERE recorded_at>='2026-10-15+05' AND recorded_at<'2026-10-16+05'", "SELECT sum(quantity*unit_price) FROM operational.material_usage WHERE recorded_at>='2025-01-01+05' AND recorded_at<'2027-01-01+05'"]
]

def drop_indexes():sql('DROP INDEX IF EXISTS '+','.join('operational.'+n for n in NAMES)+';ANALYZE;')
def fingerprint(q):return hashlib.sha256('\n'.join(sorted(sql(q,tuples=True).stdout.splitlines())).encode()).hexdigest()
def measure(q,label):
    plans=[]
    for i in range(REPEATS+1):
        p=json.loads(sql('EXPLAIN (ANALYZE,BUFFERS,FORMAT JSON) '+q,tuples=True).stdout)[0]
        if i:plans.append(p)
    times=[p['Execution Time'] for p in plans];median=statistics.median(times)
    representative=min(plans,key=lambda p:abs(p['Execution Time']-median))
    (OUT/(label+'.json')).write_text(json.dumps(representative,ensure_ascii=False,indent=2)+'\n')
    return {'median_ms':median,'samples_ms':times,'plan':representative['Plan']['Node Type'],'representative_file':label+'.json'}

def business_queries():
    result=[];config=json.loads((ROOT/'data/generation_config.json').read_text())
    for p in sorted((ROOT/'queries').glob('q*.sql')):
        q='\n'.join(l for l in p.read_text().splitlines() if not l.startswith('\\')).strip().rstrip(';')
        q=q.replace(":'as_of'","'"+config['as_of']+"'").replace(":'period_from'","'2026-10-05 00:00+05'").replace(":'period_to'","'2026-10-06 00:00+05'")
        result.append((p.stem,q))
    return result

def main():
    summary=[];business=[]
    active_crew=sql("SELECT crew_id FROM operational.work_order WHERE status='planned' AND reserved_start>='2026-12-01+05' AND reserved_start<'2027-01-01+05' GROUP BY crew_id ORDER BY count(*) DESC,crew_id LIMIT 1",tuples=True).stdout.strip()
    if not active_crew:raise RuntimeError('Нет планов для непустой контрольной выборки активного графика')
    QUERIES[1]=[q.replace('crew_id=3','crew_id='+active_crew) for q in QUERIES[1]]
    definitions=[s.strip() for s in '\n'.join(l for l in (ROOT/'indexes/create_indexes.sql').read_text().splitlines() if not l.startswith('--')).split(';') if 'CREATE INDEX' in s]
    drop_indexes()
    for name,q in business_queries():business.append({'query_name':name,'query':q,'fingerprint_before':fingerprint(q),'before':measure(q,name+'_before')})
    try:
        for name,definition,queries in zip(NAMES,definitions,QUERIES):
            for variant,q in zip(['narrow','wide'],queries):
                drop_indexes();expected=fingerprint(q);prefix=name if variant=='narrow' else name+'_wide'
                before=measure(q,prefix+'_before');sql(definition+';ANALYZE;');after=measure(q,prefix+'_after')
                assert fingerprint(q)==expected,'Изменился ответ при создании индекса'
                summary.append({'index':name,'variant':variant,'query':q,'runs':{'before':before,'after':after},'index_bytes':int(sql(f"SELECT pg_relation_size('operational.{name}')",tuples=True).stdout),'same_result':True})
        # Тот же набор в ином физическом порядке, без изменения операционной таблицы.
        sql('CREATE SCHEMA benchmark_scratch;CREATE TABLE benchmark_scratch.usage AS SELECT * FROM operational.material_usage ORDER BY md5(id::text);ANALYZE benchmark_scratch.usage;')
        q=QUERIES[2][0].replace('operational.material_usage','benchmark_scratch.usage');expected=fingerprint(q)
        before=measure(q,'brin_unordered_before');sql('CREATE INDEX brin_unordered ON benchmark_scratch.usage USING brin(recorded_at) WITH(pages_per_range=2);ANALYZE benchmark_scratch.usage;');after=measure(q,'brin_unordered_after')
        control={'physical_order':'md5(id), без временной сортировки','query':q,'before':before,'after':after,'same_result':fingerprint(q)==expected}
    finally:
        sql('DROP SCHEMA IF EXISTS benchmark_scratch CASCADE;');file(ROOT/'indexes/create_indexes.sql')
    for b in business:
        b['after']=measure(b['query'],b['query_name']+'_after');b['same_result']=fingerprint(b['query'])==b.pop('fingerprint_before');assert b['same_result']
    environment={'database':DATABASE,'version':sql('SELECT version()',tuples=True).stdout.strip(),'measured_repeats':REPEATS,'warmups':1,'cache':'прогретая; перезапуск сервера и сброс кеша не выполнялись','relations':json.loads(sql("SELECT json_agg(t) FROM (SELECT relname,pg_relation_size(oid) bytes FROM pg_class WHERE oid IN ('operational.operation'::regclass,'operational.work_order'::regclass,'operational.material_usage'::regclass))t",tuples=True).stdout)}
    for filename,value in [('summary.json',summary),('business_queries.json',business),('brin_order_control.json',control),('environment.json',environment)]:
        (OUT/filename).write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps({'cases':len(summary),'business_queries':len(business),'repeats':REPEATS,'same_results':all(b['same_result'] for b in business)},ensure_ascii=False))

if __name__=='__main__':main()
