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
meaning={'id': 'Внутренний номер записи. PostgreSQL присваивает его автоматически',
 'code': 'Уникальный код для поиска и обмена данными',
 'name': 'Наименование',
 'contact_email': 'Адрес для связи с заказчиком, если он известен',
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
 'full_name': 'ФИО сотрудника',
 'qualification': 'Квалификационная категория',
 'employed_from': 'Начало работы в организации',
 'employed_to': 'Окончание работы, NULL — продолжается',
 'employee_id': 'Ссылка на сотрудника',
 'crew_id': 'Ссылка на бригаду',
 'role': 'Роль в бригаде. Значение foreman обозначает бригадира',
 'valid_from': 'Начало действия участия включительно',
 'valid_to': 'С этого момента сотрудник уже не в бригаде. NULL означает открытый период',
 'number': 'Уникальный номер наряда',
 'customer_id': 'Ссылка на заказчика',
 'well_id': 'Ссылка на скважину',
 'work_type': 'Вид ГРП. В Q5 длительность сравнивается внутри одного вида',
 'reason': 'Основание для проведения работ',
 'priority': 'Приоритет заявки. В учебных данных используются значения от 1 до 3',
 'status': 'Текущее состояние объекта',
 'registered_at': 'Дата регистрации обращения',
 'baseline_end': 'Первый согласованный срок. От него считаем просрочку, даже если план изменился',
 'planned_start': 'Когда по текущему плану должны начаться работы',
 'planned_end': 'Когда по текущему плану должны закончиться работы',
 'reserved_start': 'С какого момента ресурс забронирован',
 'reserved_end': 'Когда заканчивается бронь ресурса',
 'actual_start': 'Когда фактически начались работы',
 'actual_end': 'Когда закончились работы. До завершения поле пустое',
 'occupied_start': 'Когда бригада стала занята, включая подготовку',
 'occupied_end': 'Когда бригада освободилась после выезда',
 'accepted_at': 'Дата приёмки результата заказчиком',
 'acceptance_number': 'Номер акта приёмки. Для принятого наряда обязателен',
 'material_confirmed': 'Расход проверен. Даже если ничего не списали, это нужно подтвердить',
 'work_order_id': 'Ссылка на заявку-наряд',
 'sequence_no': 'Порядок операции внутри наряда',
 'operation_type': 'Код учитываемой операции',
 'stage_no': 'Номер стадии ГРП. В одной стадии может быть несколько операций',
 'fluid_m3': 'Сводный объём жидкости, м³',
 'max_pressure_mpa': 'Сводное максимальное давление, МПа',
 'inventory_number': 'Уникальный инвентарный номер',
 'category': 'Категория оборудования или материала',
 'model': 'Условная модель агрегата',
 'available': 'Текущая доступность для нового назначения',
 'equipment_id': 'Ссылка на агрегат',
 'hourly_rate': 'Историческая учётная ставка, руб/ч',
 'released': 'Резерв снят. Фактическое использование техники остаётся в истории',
 'unit': 'Базовая единица измерения',
 'operation_id': 'Ссылка на производственную операцию',
 'material_id': 'Ссылка на материал',
 'recorded_at': 'Момент регистрации расхода',
 'quantity': 'Израсходованное количество в базовой единице',
 'unit_price': 'Цена единицы при расходе, руб',
 'started_at': 'Начало простоя включительно',
 'ended_at': 'С этого момента простой закончился. NULL означает, что он продолжается',
 'comment': 'Пояснение причины простоя'}
specific_meaning = {
    'work_order.crew_id': 'Назначенная бригада. У новой заявки поле может быть пустым',
    'work_order.status': 'Этап наряда. В витрину входят только принятые наряды со статусом accepted',
    'downtime.reason': 'Код причины простоя',
    'equipment_assignment.actual_start': 'Когда начали использовать агрегат',
    'equipment_assignment.actual_end': 'Когда закончили использовать агрегат',
    'equipment.category': 'Вид техники',
    'material.category': 'Группа материалов',
}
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
comments=[];lines=['# Словарь данных','', 'Сформирован по созданной схеме. NULL означает отсутствие значения. Единицы указаны в назначении полей.','']
for name,cols in tables.items():
    comments.append(f"COMMENT ON TABLE operational.{name} IS '{names[name]}';")
    lines += ['## '+names[name]+' — '+name,'','| Поле | Тип PostgreSQL | NULL | Назначение |','|---|---|---|---|']
    for c in cols:
        desc = specific_meaning.get(f"{name}.{c['column_name']}", meaning[c['column_name']])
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
    parent_count = '0..1' if nullable else '1..1'
    return f'{parent} -> {child} [label="{parent_count} : 0..*", arrowsize=0.7];'


physical_rules = {'crew': ['CHECK: active_to > active_from'],
                  'crew_membership': ['CHECK: valid_to > valid_from', 'EXCLUDE: сотрудник / период', 'EXCLUDE: бригадир / период бригады'],
                  'work_order': ['CHECK: статус, резерв, состояние, факт, акт', 'EXCLUDE: бригада / период'],
                  'equipment_assignment': ['CHECK: даты резерва и факта', 'EXCLUDE: агрегат / период'],
                  'downtime': ['EXCLUDE: наряд / период'],
                  'material_usage': ['CHECK: количество > 0, цена ≥ 0, без NaN']}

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
        if mode.startswith('physical'):
            rows += ['UNIQUE: (' + ', '.join(k['columns']) + ')' for k in unique_keys if k['table_name'] == name]
            rows += physical_rules.get(name, [])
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
 'logical_resources':['crew','employee','crew_membership','work_order','equipment','equipment_assignment'],
 'logical_materials':['operation','material','material_usage']
}.items():diagram(key,selected)
for k,v in groups.items():diagram(k,v)
star='''digraph Mart {
graph [rankdir=TB,bgcolor="white",pad="0.3",nodesep="0.6"];
node [shape=box,fontname="Arial",style=filled,fillcolor="#e5edf3",margin="0.2"];
dim_well [label="dim_well\\nСкважина\\nPK well_id"];
dim_crew [label="dim_crew\\nБригада SCD-2\\nPK crew_key, исходный crew_id\\nБригадир и численность\\nvalid_from, valid_to, is_current"];
dim_date [label="dim_date\\nДата приёмки\\nPK date_key"];
fact_work_order [label="fact_work_order\\nОдин принятый наряд\\nPK work_order_id\\nFK well_id, crew_key, acceptance_date\\nДлительность и простой\\nЗадержка и число операций\\nСтоимость материалов",fillcolor="#ffffff"];
{rank=same; dim_well; dim_crew; dim_date;}
dim_well -> fact_work_order [label="1..1 : 0..*"];
dim_crew -> fact_work_order [label="1..1 : 0..*"];
dim_date -> fact_work_order [label="1..1 : 0..*"];
}'''
(directory/'mart.dot').write_text(star)
for fmt in ['svg','png']:subprocess.run(['dot','-T'+fmt,'-Gdpi=150',str(directory/'mart.dot'),'-o',str(directory/('mart.'+fmt))],check=True)
print('Словарь, комментарии и диаграммы готовы')
