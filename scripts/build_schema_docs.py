#!/usr/bin/env python3
"""Словарь и диаграммы из реально созданной структуры PostgreSQL."""
import json,subprocess,html
from db import ROOT,sql
names={'customer': 'Заказчик',
 'well': 'Скважина',
 'crew': 'Бригада',
 'employee': 'Сотрудник',
 'crew_membership': 'Участие в бригаде',
 'work_order': 'Заявка-наряд',
 'operation': 'Операция',
 'equipment': 'Оборудование',
 'equipment_assignment': 'Назначение техники',
 'material': 'Материал',
 'material_usage': 'Расход',
 'downtime': 'Простой'}
meaning={'id': 'Первичный идентификатор',
 'code': 'Уникальный деловой код',
 'name': 'Наименование',
 'contact_email': 'Учебный контактный адрес',
 'active': 'Доступность объекта для нового учёта',
 'field_name': 'Условное месторождение',
 'pad_number': 'Номер куста',
 'well_number': 'Номер скважины на кусте',
 'depth_m': 'Глубина скважины в метрах',
 'trajectory': 'Тип траектории скважины',
 'specialization': 'Специализация бригады',
 'active_from': 'Начало деятельности бригады',
 'active_to': 'Окончание деятельности, NULL — продолжается',
 'personnel_number': 'Уникальный табельный номер',
 'full_name': 'Синтетическое имя сотрудника',
 'qualification': 'Квалификационная категория',
 'employed_from': 'Начало работы в организации',
 'employed_to': 'Окончание работы, NULL — продолжается',
 'employee_id': 'Ссылка на сотрудника',
 'crew_id': 'Ссылка на бригаду',
 'role': 'Роль сотрудника в бригаде',
 'valid_from': 'Начало действия участия включительно',
 'valid_to': 'Окончание участия исключительно, NULL — открыто',
 'number': 'Уникальный номер наряда',
 'customer_id': 'Ссылка на заказчика',
 'well_id': 'Ссылка на скважину',
 'work_type': 'Вид работ: single или multi',
 'reason': 'Основание работ или код причины простоя',
 'priority': 'Приоритет 1–3',
 'status': 'Текущее состояние объекта',
 'registered_at': 'Дата регистрации обращения',
 'baseline_end': 'Неизменяемый исходный срок завершения',
 'planned_start': 'Текущее плановое начало исполнения',
 'planned_end': 'Текущее плановое окончание исполнения',
 'reserved_start': 'Начало плановой занятости ресурса',
 'reserved_end': 'Окончание плановой занятости ресурса',
 'actual_start': 'Фактическое начало исполнения',
 'actual_end': 'Фактическое окончание исполнения, NULL — открыто',
 'occupied_start': 'Начало фактической занятости бригады с подготовкой',
 'occupied_end': 'Окончание занятости бригады с завершением выезда',
 'accepted_at': 'Дата приёмки результата заказчиком',
 'acceptance_number': 'Реквизит условного акта приёмки',
 'material_confirmed': 'Расход проверен, отсутствие строк может означать подтверждённый ноль',
 'work_order_id': 'Ссылка на заявку-наряд',
 'sequence_no': 'Порядок операции внутри наряда',
 'operation_type': 'Код учитываемой операции',
 'stage_no': 'Номер стадии ГРП, не равен числу операций',
 'fluid_m3': 'Сводный объём жидкости, м³',
 'max_pressure_mpa': 'Сводное максимальное давление, МПа',
 'inventory_number': 'Уникальный инвентарный номер',
 'category': 'Категория оборудования или материала',
 'model': 'Условная модель агрегата',
 'available': 'Текущая доступность для нового назначения',
 'equipment_id': 'Ссылка на агрегат',
 'hourly_rate': 'Историческая учётная ставка, руб/ч',
 'released': 'Резерв освобождён; отмена не стирает запись',
 'unit': 'Базовая единица измерения',
 'operation_id': 'Ссылка на производственную операцию',
 'material_id': 'Ссылка на материал',
 'recorded_at': 'Момент регистрации расхода',
 'quantity': 'Израсходованное количество в базовой единице',
 'unit_price': 'Цена единицы при расходе, руб',
 'started_at': 'Начало простоя включительно',
 'ended_at': 'Окончание простоя исключительно, NULL — открыто',
 'comment': 'Пояснение причины простоя'}
meta=json.loads(sql("""SELECT json_agg(row_to_json(t)) FROM (
 SELECT table_name,column_name,ordinal_position,is_nullable,
 CASE WHEN data_type='numeric' THEN 'numeric('||numeric_precision||','||numeric_scale||')' ELSE data_type END AS type,
 column_default,is_identity
 FROM information_schema.columns WHERE table_schema='operational' ORDER BY table_name,ordinal_position) t""",tuples=True).stdout)
fks=json.loads(sql("""SELECT json_agg(row_to_json(t)) FROM (
 SELECT r.relname AS child,a.attname AS column_name,p.relname AS parent
 FROM pg_constraint c JOIN pg_class r ON r.oid=c.conrelid JOIN pg_namespace n ON n.oid=r.relnamespace
 JOIN pg_class p ON p.oid=c.confrelid JOIN pg_attribute a ON a.attrelid=r.oid AND a.attnum=c.conkey[1]
 WHERE n.nspname='operational' AND c.contype='f') t""",tuples=True).stdout)
tables={n:[r for r in meta if r['table_name']==n] for n in names}
unique_keys=json.loads(sql("""SELECT coalesce(json_agg(row_to_json(t)),'[]') FROM (
 SELECT r.relname AS table_name,array_agg(a.attname ORDER BY k.ord) AS columns
 FROM pg_constraint c JOIN pg_class r ON r.oid=c.conrelid JOIN pg_namespace n ON n.oid=r.relnamespace
 CROSS JOIN LATERAL unnest(c.conkey) WITH ORDINALITY k(attnum,ord)
 JOIN pg_attribute a ON a.attrelid=r.oid AND a.attnum=k.attnum
 WHERE n.nspname='operational' AND c.contype='u' GROUP BY r.relname,c.oid) t""",tuples=True).stdout)
comments=[];lines=['# Словарь данных','', 'Сформирован по созданной схеме. NULL означает отсутствие значения; единицы указаны в назначении полей.','']
for name,cols in tables.items():
    comments.append(f"COMMENT ON TABLE operational.{name} IS '{names[name]}';")
    lines += ['## '+names[name]+' — '+name,'','| Поле | Тип PostgreSQL | NULL | Назначение |','|---|---|---|---|']
    for c in cols:
        desc=meaning[c['column_name']]
        comments.append(f"COMMENT ON COLUMN operational.{name}.{c['column_name']} IS '{desc}';")
        lines.append(f"| {c['column_name']} | {c['type']} | {'да' if c['is_nullable']=='YES' else 'нет'} | {desc} |")
    lines.append('')
(ROOT/'docs/data_dictionary.md').write_text('\n'.join(lines).rstrip()+'\n')
(ROOT/'ddl/03_comments.sql').write_text('\n'.join(comments)+'\n')
sql('\n'.join(comments))
directory=ROOT/'docs/models';directory.mkdir(exist_ok=True)
groups={'physical_work':['customer','well','crew','work_order','operation','downtime'],'physical_resources':['employee','crew_membership','crew','equipment','equipment_assignment','material','material_usage','operation','work_order']}

def relationship(parent, child, mode, nullable):
    if mode == 'conceptual':
        return f'{parent} -> {child} [arrowhead=none];'
    parent_count = '0..1' if nullable else '1'
    return f'{parent} -> {child} [label="{parent_count} : 0..*", arrowsize=0.7];'


def diagram(mode,selected):
    dot=['digraph G {','graph [rankdir=LR,bgcolor="white",pad="0.25",nodesep="0.35",ranksep="0.7",fontname="Arial"];','node [shape=plain,fontname="Arial"];','edge [fontname="Arial Bold",fontsize=18,fontcolor="#174c40",color="#425569"];']
    for name in selected:
        if mode=='conceptual':rows=[names[name]]
        elif mode.startswith('logical'):
            keys=['id']+[f['column_name'] for f in fks if f['child']==name]
            others=[c['column_name'] for c in tables[name] if c['column_name'] not in keys]
            required={c['column_name']:c['is_nullable']=='NO' for c in tables[name]}
            rows=[names[name]+' / '+name]+[x+(' PK' if x=='id' else ' FK' if x in keys else '')+(' !' if required[x] else ' ?') for x in keys+others]
            rows+=['AK: ('+', '.join(k['columns'])+')' for k in unique_keys if k['table_name']==name]
        else:rows=[name]+[c['column_name']+(' PK' if c['column_name']=='id' else ' FK' if any(f['child']==name and f['column_name']==c['column_name'] for f in fks) else '')+': '+c['type'].replace('timestamp with time zone','timestamptz').replace('character varying','varchar')+(' ?' if c['is_nullable']=='YES' else '') for c in tables[name]]
        cell=''.join('<TR><TD ALIGN="LEFT" BGCOLOR="'+('#dce7ef' if i==0 else '#ffffff')+'">'+html.escape(v)+'</TD></TR>' for i,v in enumerate(rows))
        dot.append(f'{name} [label=<<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" CELLPADDING="6">{cell}</TABLE>>];')
    for f in fks:
        if f['child'] in selected and f['parent'] in selected:
            nullable=next(c['is_nullable'] for c in tables[f['child']] if c['column_name']==f['column_name'])=='YES'
            dot.append(relationship(f['parent'], f['child'], mode, nullable))
    dot.append('}')
    p=directory/(mode+'.dot');p.write_text('\n'.join(dot))
    for fmt in ['svg','png']:
        subprocess.run(['dot','-T'+fmt,'-Gdpi=150',str(p),'-o',str(directory/(mode+'.'+fmt))],check=True)

diagram('conceptual',list(names));diagram('logical',list(names))
for key,selected in {
 'logical_orders':['customer','well','crew','work_order'],
 'logical_events':['work_order','operation','downtime'],
 'logical_resources':['crew','employee','crew_membership','equipment','equipment_assignment'],
 'logical_materials':['operation','material','material_usage']
}.items():diagram(key,selected)
for k,v in groups.items():diagram(k,v)
star='''digraph Mart {
graph [rankdir=TB,bgcolor="white",pad="0.3",nodesep="0.6"];
node [shape=box,fontname="Arial",style=filled,fillcolor="#e5edf3",margin="0.2"];
dim_well [label="dim_well\\nСкважина"];
dim_crew [label="dim_crew\\nБригада SCD-2\\nБригадир и численность"];
dim_date [label="dim_date\\nДата приёмки"];
fact_work_order [label="fact_work_order\\nОдин принятый наряд\\nДлительность и простой\\nЗадержка и число операций\\nСтоимость материалов",fillcolor="#ffffff"];
{rank=same; dim_well; dim_crew; dim_date;}
dim_well -> fact_work_order [label="1 : M"];
dim_crew -> fact_work_order [label="1 : M"];
dim_date -> fact_work_order [label="1 : M"];
}'''
(directory/'mart.dot').write_text(star)
for fmt in ['svg','png']:subprocess.run(['dot','-T'+fmt,'-Gdpi=150',str(directory/'mart.dot'),'-o',str(directory/('mart.'+fmt))],check=True)
constraints=json.loads(sql("SELECT json_agg(row_to_json(t)) FROM (SELECT r.relname AS table_name,c.conname AS name,pg_get_constraintdef(c.oid) AS definition FROM pg_constraint c JOIN pg_class r ON r.oid=c.conrelid JOIN pg_namespace n ON n.oid=r.relnamespace WHERE n.nspname='operational' ORDER BY r.relname,c.conname) t",tuples=True).stdout)
(ROOT/'docs/constraints.md').write_text('# Фактические ограничения\n\n'+'\n'.join('## '+c['table_name']+' / '+c['name']+'\n\n`'+c['definition']+'`\n' for c in constraints))
print('Словарь, комментарии и диаграммы готовы')
