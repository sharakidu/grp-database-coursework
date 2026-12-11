#!/usr/bin/env python3
"""Воспроизводимая условная нагрузка и направленные календарные сценарии."""
from pathlib import Path
from datetime import datetime, timedelta, timezone
import random, json, argparse, calendar

ROOT=Path(__file__).resolve().parents[1]
TZ=timezone(timedelta(hours=5))

def literal(value):
    if value is None:return 'NULL'
    if isinstance(value,bool):return str(value).lower()
    if isinstance(value,datetime):value=value.isoformat()
    if isinstance(value,(int,float)):return str(value)
    return "'"+str(value).replace("'","''")+"'"

def intersects(a,b,c,d):return a<(d or datetime.max.replace(tzinfo=TZ)) and c<(b or datetime.max.replace(tzinfo=TZ))

def generate(config,output, *, standalone=True):
    rng=random.Random(config['seed']);asof=datetime.fromisoformat(config['as_of'])
    if config['crews']!=6 or config['orders_per_crew_month']!=5:
        raise ValueError('Проверенный профиль: 6 бригад и 5 обращений на бригаду в месяц')
    rows={n:[] for n in ['customer','well','crew','employee','crew_membership','equipment','material','work_order','operation','equipment_assignment','material_usage','downtime']}
    def add(table,**values):rows[table].append(values)
    beginning=datetime(config['start_year'],1,1,tzinfo=TZ);change=beginning.replace(year=beginning.year+1)
    for i in range(1,6):add('customer',id=i,code=f'CUSTOMER-{i:02}',name=f'Учебный заказчик {i}',contact_email=f'contact{i}@example.invalid')
    for i in range(1,121):add('well',id=i,code=f'W-{i:04}',field_name=f'Условное месторождение {(i-1)//40+1}',pad_number=f'{((i-1)//10)%4+1}',well_number=f'{i:03}',depth_m=round(rng.uniform(1800,3600),2),trajectory=rng.choice(['horizontal','horizontal','vertical']))
    for c in range(1,7):
        add('crew',id=c,code=f'CREW-{c:02}',name=f'Бригада ГРП {c}',specialization='universal',active_from=beginning)
        for j in range(15):
            emp=(c-1)*15+j+1;role='foreman' if j==0 else 'engineer' if j<3 else 'driver' if j>11 else 'operator'
            add('employee',id=emp,personnel_number=f'EMP-{emp:04}',full_name=f'Синтетический сотрудник {emp:03}',qualification=role,employed_from=beginning)
            add('crew_membership',employee_id=emp,crew_id=c,role=role,valid_from=beginning,valid_to=change if j==0 else change.replace(month=7) if emp==15 else None)
            if j==0:add('crew_membership',employee_id=emp,crew_id=c%6+1,role=role,valid_from=change,valid_to=None)
    categories=['pump','blender','control','hydration','chemical']
    for i in range(1,61):add('equipment',id=i,inventory_number=f'EQ-{i:04}',category=categories[(i-1)%5],model=f'Учебная модель {categories[(i-1)%5]}',available=True)
    for i in range(1,26):
        cat='proppant' if i<=8 else 'chemical' if i<=20 else 'fluid'
        add('material',id=i,code=f'MAT-{i:03}',name=f'Учебный материал {i:02}',category=cat,unit='kg' if cat=='proppant' else 'l' if cat=='chemical' else 'm3')
    # Кандидаты сортируются по времени, чтобы общий парк распределялся хронологически.
    candidates=[]
    for month in range(config['months']):
        year=config['start_year']+month//12;mo=month%12+1;last=calendar.monthrange(year,mo)[1]
        for slot,anchor in enumerate([2,8,14,20,last]):
            for c in range(1,7):
                day=anchor if slot in (0,4) else anchor+rng.choice([-1,0,1])
                if year==asof.year and mo==asof.month and slot==0:day=1 if c<=2 else 2
                plan=datetime(year,mo,day,6,tzinfo=TZ)+timedelta(minutes=c*70+rng.randint(0,100))
                candidates.append((plan,c,slot))
    candidates.sort();opid=aid=uid=did=0;equipment_periods={e['id']:[] for e in rows['equipment']};well_periods={i:[] for i in range(1,121)}
    open_crews=set()
    for oid,(plan,c,slot) in enumerate(candidates,1):
        work_type=rng.choices(['single','multi'],[.35,.65])[0];stages=1 if work_type=='single' else rng.choice([2,3,4])
        duration=rng.choice([16,18,22,26,30]) if slot!=4 else rng.choice([22,26,30])
        pend=plan+timedelta(hours=rng.choice([20,24,28]));actual=plan+timedelta(hours=rng.choice([0,0,2,4,6]));end=actual+timedelta(hours=duration)
        status=rng.choices(['accepted','completed','cancelled','terminated'],[.82,.08,.05,.05])[0]
        if status=='terminated':end=actual+timedelta(hours=8)
        if plan>asof:
            status=rng.choices(['new','approved','planned'],[.12,.18,.70])[0]
            if c in open_crews:status=rng.choice(['new','approved'])
        elif plan.year==asof.year and plan.month==asof.month and slot==0 and c in (1,2):
            status='paused' if c==1 else 'in_progress';actual=asof-timedelta(hours=7+c/4);end=None
        elif status!='cancelled' and end+timedelta(hours=2)>asof:
            # Не записываем будущее закрытие выезда как уже состоявшийся факт.
            status='planned' if actual>asof else 'in_progress'
            if status=='planned':actual=None
            end=None
        # Завершение могло состояться до среза, а приёмка через 2 ч — ещё нет.
        if status=='accepted' and end+timedelta(hours=2)>asof:status='completed'
        started=status in ('accepted','completed','terminated','paused','in_progress');scheduled=status not in ('new','approved')
        if started and end is None:open_crews.add(c)
        rs=plan-timedelta(hours=3) if scheduled else None;re=pend+timedelta(hours=3) if scheduled else None
        busy_start=actual-timedelta(hours=3) if started else None;busy_end=end+timedelta(hours=2) if started and end else None
        interval=(busy_start,busy_end) if started else (rs,re)
        wells=list(range(1,121));rng.shuffle(wells)
        well=next(w for w in wells if not started or not any(intersects(actual,end,a,b) for a,b in well_periods[w]))
        if started:well_periods[well].append((actual,end))
        add('work_order',id=oid,number=f'GRP-{plan.year}-{oid:05}',customer_id=rng.randint(1,5),well_id=well,crew_id=c if scheduled else None,work_type=work_type,reason='Учебная заявка на проведение ГРП',priority=rng.choices([1,2,3],[.2,.5,.3])[0],status=status,registered_at=min(plan-timedelta(days=rng.randint(7,21)),asof-timedelta(days=1)),baseline_end=pend if scheduled else None,planned_start=plan if scheduled else None,planned_end=pend if scheduled else None,reserved_start=rs,reserved_end=re,actual_start=actual if started else None,actual_end=end if started else None,occupied_start=busy_start,occupied_end=busy_end,accepted_at=end+timedelta(hours=2) if status=='accepted' else None,acceptance_number=f'ACT-{oid:05}' if status=='accepted' else None,material_confirmed=status in ('completed','accepted','terminated'))
        if not scheduled:continue
        for cat in categories+(['pump'] if rng.random()<.18 else []):
            pool=[e['id'] for e in rows['equipment'] if e['category']==cat and (status=='cancelled' or not any(intersects(*interval,a,b) for a,b in equipment_periods[e['id']]))]
            if not pool:raise ValueError(f'Недостаточно оборудования {cat} для {oid}')
            eq=rng.choice(pool);aid+=1
            if status!='cancelled':equipment_periods[eq].append(interval)
            add('equipment_assignment',id=aid,work_order_id=oid,equipment_id=eq,reserved_start=rs,reserved_end=re,actual_start=busy_start,actual_end=busy_end,hourly_rate=1000+categories.index(cat)*450,released=status=='cancelled')
        if status=='cancelled':continue
        types=[('preparation',None)]+([('test',1)] if rng.random()<.7 else [])+[(t,s) for s in range(1,stages+1) for t in ['injection','displacement']]+[('demobilization',None)]
        n=len(types);material_bag=rng.sample(range(1,26),3)
        for j,(typ,stage) in enumerate(types):
            opid+=1;os='planned';st=finish=None
            if started:
                if end:
                    if status=='terminated' and j>=2:os='skipped'
                    else:
                        count=2 if status=='terminated' else n;st=actual+(end-actual)*j/count;finish=actual+(end-actual)*(j+1)/count;os='completed'
                elif j==0:st=actual;finish=actual+timedelta(hours=2);os='completed'
                elif j==1:st=actual+timedelta(hours=2);os='running'
            add('operation',id=opid,work_order_id=oid,sequence_no=j+1,operation_type=typ,stage_no=stage,status=os,planned_start=plan+(pend-plan)*j/n,planned_end=plan+(pend-plan)*(j+1)/n,actual_start=st,actual_end=finish,fluid_m3=round(rng.uniform(5,150),3) if st and typ=='injection' else None,max_pressure_mpa=round(rng.uniform(20,65),3) if st and typ=='injection' else None)
            if os=='completed':
                for k in range(rng.randint(1,3)):
                    uid+=1;mid=rng.choice(material_bag)
                    add('material_usage',id=uid,operation_id=opid,material_id=mid,recorded_at=st+(finish-st)*(k+1)/4,quantity=round(rng.triangular(10,3000,300),3),unit_price=round(10+mid*3+rng.uniform(0,4),2))
        if started and (rng.random()<.22 or status=='paused'):
            did+=1;add('downtime',id=did,work_order_id=oid,started_at=actual+timedelta(hours=3),ended_at=None if status=='paused' else actual+timedelta(hours=4),reason=rng.choices(['delivery','weather','equipment','well_not_ready'],[.3,.15,.25,.3])[0],comment='Синтетический сценарий ожидания; входит в календарную длительность операции')
    output.parent.mkdir(parents=True,exist_ok=True)
    rows['material_usage'].sort(key=lambda r:(r['recorded_at'],r['id']))
    with output.open('w') as f:
        if standalone:
            f.write('\\set ON_ERROR_STOP on\nBEGIN;\n')
        f.write('SET LOCAL search_path=operational,public;\n')
        for table,data in rows.items():
            if not data:continue
            cols=list(data[0])
            for start in range(0,len(data),200):
                f.write(f'INSERT INTO {table} ({",".join(cols)}) VALUES\n')
                f.write(',\n'.join('('+','.join(literal(r[c]) for c in cols)+')' for r in data[start:start+200])+';\n')
            f.write(f"SELECT setval(pg_get_serial_sequence('{table}','id'),(SELECT max(id) FROM {table}));\n")
        if standalone:
            f.write('COMMIT;\nANALYZE;\n')
    summary={'config':config,'rows':{k:len(v) for k,v in rows.items()},'statuses':{s:sum(r['status']==s for r in rows['work_order']) for s in sorted({r['status'] for r in rows['work_order']})}}
    (output.parent/'manifest.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n');print(json.dumps(summary,ensure_ascii=False,indent=2));return rows

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--config',type=Path,default=ROOT/'data/generation_config.json')
    p.add_argument('--output',type=Path,default=ROOT/'data/generated/seed.sql')
    p.add_argument('--within-transaction',action='store_true',help='Подготовить данные для уже открытой транзакции')
    a=p.parse_args()
    generate(json.loads(a.config.read_text()),a.output,standalone=not a.within_transaction)
