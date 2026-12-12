#!/usr/bin/env python3
"""Воспроизводимая условная нагрузка и направленные календарные сценарии."""
from collections import Counter
from pathlib import Path
from datetime import datetime, timedelta, timezone
import argparse
import calendar
import json
import random

ROOT = Path(__file__).resolve().parents[1]
TZ = timezone(timedelta(hours=5))
SMALLINT_MAX = 32767


def literal(value):
    if value is None:
        return 'NULL'
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, datetime):
        value = value.isoformat()
    if isinstance(value, (int, float)):
        return str(value)
    return "'" + str(value).replace("'", "''") + "'"


def intersects(start, end, other_start, other_end):
    return (other_end is None or start < other_end) and (end is None or other_start < end)


def available(periods, interval):
    return not any(intersects(*interval, *period) for period in periods)


def generate(config, output, *, standalone=True):
    rng = random.Random(config['seed'])
    as_of = datetime.fromisoformat(config['as_of'])
    if config['crews'] != 6 or config['orders_per_crew_month'] != 5:
        raise ValueError('Проверенный профиль: 6 бригад и 5 обращений на бригаду в месяц')
    tables = [
        'customer', 'well', 'crew', 'employee', 'crew_membership', 'equipment', 'material',
        'work_order', 'operation', 'equipment_assignment', 'material_usage', 'downtime',
    ]
    rows = {table: [] for table in tables}

    def add(table, **values):
        rows[table].append(values)

    categories = create_reference_data(config, rng, add)
    candidates = build_schedule(config, rng, as_of)
    create_orders(rows, add, categories, candidates, rng, as_of)
    write_seed(rows, output, standalone)
    summary = {
        'config': config,
        'rows': {table: len(records) for table, records in rows.items()},
        'statuses': dict(sorted(Counter(order['status'] for order in rows['work_order']).items())),
    }
    manifest = json.dumps(summary, ensure_ascii=False, indent=2)
    (output.parent / 'manifest.json').write_text(manifest + '\n')
    print(manifest)
    return rows


def create_reference_data(config, rng, add):
    beginning = datetime(config['start_year'], 1, 1, tzinfo=TZ)
    change = beginning.replace(year=beginning.year + 1)
    for i in range(1, 6):
        add('customer',
            id=i,
            code=f'CUSTOMER-{i:02}',
            name=f'Учебный заказчик {i}',
            contact_email=f'contact{i}@example.invalid',
        )
    for i in range(1, 121):
        add('well',
            id=i,
            code=f'W-{i:04}',
            field_name=f'Условное месторождение {(i - 1) // 40 + 1}',
            pad_number=f'{(i - 1) // 10 % 4 + 1}',
            well_number=f'{i:03}',
            depth_m=round(rng.uniform(1800, 3600), 2),
            trajectory=rng.choice(['horizontal', 'horizontal', 'vertical']),
        )
    for crew_id in range(1, 7):
        add('crew',
            id=crew_id,
            code=f'CREW-{crew_id:02}',
            name=f'Бригада ГРП {crew_id}',
            specialization='universal',
            active_from=beginning,
        )
        for j in range(15):
            emp = (crew_id - 1) * 15 + j + 1
            role = 'foreman' if j == 0 else 'engineer' if j < 3 else 'driver' if j > 11 else 'operator'
            add('employee',
                id=emp,
                personnel_number=f'EMP-{emp:04}',
                full_name=f'Синтетический сотрудник {emp:03}',
                qualification=role,
                employed_from=beginning,
            )
            add('crew_membership',
                employee_id=emp,
                crew_id=crew_id,
                role=role,
                valid_from=beginning,
                valid_to=change if j == 0 else change.replace(month=7) if emp == 15 else None,
            )
            if j == 0:
                add('crew_membership',
                    employee_id=emp,
                    crew_id=crew_id % 6 + 1,
                    role=role,
                    valid_from=change,
                    valid_to=None,
                )
    categories = ['pump', 'blender', 'control', 'hydration', 'chemical']
    for i in range(1, 61):
        add('equipment',
            id=i,
            inventory_number=f'EQ-{i:04}',
            category=categories[(i - 1) % 5],
            model=f'Учебная модель {categories[(i - 1) % 5]}',
            available=True,
        )
    for i in range(1, 26):
        cat = 'proppant' if i <= 8 else 'chemical' if i <= 20 else 'fluid'
        add('material',
            id=i,
            code=f'MAT-{i:03}',
            name=f'Учебный материал {i:02}',
            category=cat,
            unit='kg' if cat == 'proppant' else 'l' if cat == 'chemical' else 'm3',
        )
    return categories


def build_schedule(config, rng, as_of):
    # Кандидаты сортируются по времени, чтобы общий парк распределялся хронологически.
    candidates = []
    for month in range(config['months']):
        year = config['start_year'] + month // 12
        month_no = month % 12 + 1
        last = calendar.monthrange(year, month_no)[1]
        for (slot, anchor) in enumerate([2, 8, 14, 20, last]):
            for crew_id in range(1, 7):
                day = anchor if slot in (0, 4) else anchor + rng.choice([-1, 0, 1])
                if year == as_of.year and month_no == as_of.month and (slot == 0):
                    day = 1 if crew_id <= 2 else 2
                plan = datetime(year, month_no, day, 6, tzinfo=TZ) + timedelta(minutes=crew_id * 70 + rng.randint(0, 100))
                candidates.append((plan, crew_id, slot))
    return sorted(candidates)


def create_orders(rows, add, categories, candidates, rng, as_of):
    operation_id = assignment_id = usage_id = downtime_id = 0
    equipment_periods = {e['id']: [] for e in rows['equipment']}
    well_periods = {i: [] for i in range(1, 121)}
    open_crews = set()
    for (order_id, (plan, crew_id, slot)) in enumerate(candidates, 1):
        work_type = rng.choices(['single', 'multi'], [0.35, 0.65])[0]
        stages = 1 if work_type == 'single' else rng.choice([2, 3, 4])
        duration = rng.choice([16, 18, 22, 26, 30]) if slot != 4 else rng.choice([22, 26, 30])
        planned_end = plan + timedelta(hours=rng.choice([20, 24, 28]))
        actual = plan + timedelta(hours=rng.choice([0, 0, 2, 4, 6]))
        end = actual + timedelta(hours=duration)
        status = rng.choices(['accepted', 'completed', 'cancelled', 'terminated'], [0.82, 0.08, 0.05, 0.05])[0]
        if status == 'terminated':
            end = actual + timedelta(hours=8)
        if plan > as_of:
            status = rng.choices(['new', 'approved', 'planned'], [0.12, 0.18, 0.7])[0]
            if crew_id in open_crews:
                status = rng.choice(['new', 'approved'])
        elif plan.year == as_of.year and plan.month == as_of.month and (slot == 0) and (crew_id in (1, 2)):
            status = 'paused' if crew_id == 1 else 'in_progress'
            actual = as_of - timedelta(hours=7 + crew_id / 4)
            end = None
        elif status != 'cancelled' and end + timedelta(hours=2) > as_of:
            # Не записываем будущее закрытие выезда как уже состоявшийся факт.
            status = 'planned' if actual > as_of else 'in_progress'
            if status == 'planned':
                actual = None
            end = None
        started = status in ('accepted', 'completed', 'terminated', 'paused', 'in_progress')
        scheduled = status not in ('new', 'approved')
        if started and end is None:
            open_crews.add(crew_id)
        reserve_start = plan - timedelta(hours=3) if scheduled else None
        reserve_end = planned_end + timedelta(hours=3) if scheduled else None
        busy_start = actual - timedelta(hours=3) if started else None
        busy_end = end + timedelta(hours=2) if started and end else None
        interval = (busy_start, busy_end) if started else (reserve_start, reserve_end)
        wells = list(range(1, 121))
        rng.shuffle(wells)
        well = next(w for w in wells if not started or available(well_periods[w], (actual, end)))
        if started:
            well_periods[well].append((actual, end))
        add('work_order',
            id=order_id,
            number=f'GRP-{plan.year}-{order_id:05}',
            customer_id=rng.randint(1, 5),
            well_id=well,
            crew_id=crew_id if scheduled else None,
            work_type=work_type,
            reason='Учебная заявка на проведение ГРП',
            priority=rng.choices([1, 2, 3], [0.2, 0.5, 0.3])[0],
            status=status,
            registered_at=min(plan - timedelta(days=rng.randint(7, 21)), as_of - timedelta(days=1)),
            baseline_end=planned_end if scheduled else None,
            planned_start=plan if scheduled else None,
            planned_end=planned_end if scheduled else None,
            reserved_start=reserve_start,
            reserved_end=reserve_end,
            actual_start=actual if started else None,
            actual_end=end if started else None,
            occupied_start=busy_start,
            occupied_end=busy_end,
            accepted_at=end + timedelta(hours=2) if status == 'accepted' else None,
            acceptance_number=f'ACT-{order_id:05}' if status == 'accepted' else None,
            material_confirmed=status in ('completed', 'accepted', 'terminated'),
        )
        if not scheduled:
            continue
        for cat in categories + (['pump'] if rng.random() < 0.18 else []):
            pool = [
                e['id'] for e in rows['equipment']
                if e['category'] == cat
                and (status == 'cancelled' or available(equipment_periods[e['id']], interval))
            ]
            if not pool:
                raise ValueError(f'Недостаточно оборудования {cat} для {order_id}')
            eq = rng.choice(pool)
            assignment_id += 1
            if status != 'cancelled':
                equipment_periods[eq].append(interval)
            add('equipment_assignment',
                id=assignment_id,
                work_order_id=order_id,
                equipment_id=eq,
                reserved_start=reserve_start,
                reserved_end=reserve_end,
                actual_start=busy_start,
                actual_end=busy_end,
                hourly_rate=1000 + categories.index(cat) * 450,
                released=status == 'cancelled',
            )
        if status == 'cancelled':
            continue

        types = [('preparation', None)]
        if rng.random() < 0.7:
            types.append(('test', 1))
        for stage in range(1, stages + 1):
            types.extend([('injection', stage), ('displacement', stage)])
        types.append(('demobilization', None))
        n = len(types)
        material_bag = rng.sample(range(1, 26), 3)
        for (j, (operation_type, stage)) in enumerate(types):
            operation_id += 1
            operation_status = 'planned'
            start = finish = None
            if started:
                if end:
                    if status == 'terminated' and j >= 2:
                        operation_status = 'skipped'
                    else:
                        count = 2 if status == 'terminated' else n
                        start = actual + (end - actual) * j / count
                        finish = actual + (end - actual) * (j + 1) / count
                        operation_status = 'completed'
                elif j == 0:
                    start = actual
                    finish = actual + timedelta(hours=2)
                    operation_status = 'completed'
                elif j == 1:
                    start = actual + timedelta(hours=2)
                    operation_status = 'running'
            add('operation',
                id=operation_id,
                work_order_id=order_id,
                sequence_no=j + 1,
                operation_type=operation_type,
                stage_no=stage,
                status=operation_status,
                planned_start=plan + (planned_end - plan) * j / n,
                planned_end=plan + (planned_end - plan) * (j + 1) / n,
                actual_start=start,
                actual_end=finish,
                fluid_m3=round(rng.uniform(5, 150), 3) if start and operation_type == 'injection' else None,
                max_pressure_mpa=round(rng.uniform(20, 65), 3) if start and operation_type == 'injection' else None,
            )
            if operation_status == 'completed':
                for k in range(rng.randint(1, 3)):
                    usage_id += 1
                    material_id = rng.choice(material_bag)
                    add('material_usage',
                        id=usage_id,
                        operation_id=operation_id,
                        material_id=material_id,
                        recorded_at=start + (finish - start) * (k + 1) / 4,
                        quantity=round(rng.triangular(10, 3000, 300), 3),
                        unit_price=round(10 + material_id * 3 + rng.uniform(0, 4), 2),
                    )
        if started and (rng.random() < 0.22 or status == 'paused'):
            downtime_id += 1
            add('downtime',
                id=downtime_id,
                work_order_id=order_id,
                started_at=actual + timedelta(hours=3),
                ended_at=None if status == 'paused' else actual + timedelta(hours=4),
                reason=rng.choices(['delivery', 'weather', 'equipment', 'well_not_ready'], [0.3, 0.15, 0.25, 0.3])[0],
                comment='Синтетический сценарий ожидания; входит в календарную длительность операции',
            )


def write_seed(rows, output, standalone):
    # Идентификаторы учебных таблиц и их последовательности используют smallint.
    for (table, records) in rows.items():
        if len(records) > SMALLINT_MAX:
            raise ValueError(f'{table}: {len(records)} строк, максимум для положительных идентификаторов — {SMALLINT_MAX}')
    output.parent.mkdir(parents=True, exist_ok=True)
    rows['material_usage'].sort(key=lambda r: (r['recorded_at'], r['id']))
    with output.open('w') as f:
        if standalone:
            f.write('\\set ON_ERROR_STOP on\nBEGIN;\n')
        f.write('SET LOCAL search_path=operational,public;\n')
        for (table, data) in rows.items():
            if not data:
                continue
            cols = list(data[0])
            for start in range(0, len(data), 200):
                f.write(f"INSERT INTO {table} ({','.join(cols)}) VALUES\n")
                batch = data[start:start + 200]
                values = ['(' + ','.join(literal(row[col]) for col in cols) + ')' for row in batch]
                f.write(',\n'.join(values) + ';\n')
            f.write(f"SELECT setval(pg_get_serial_sequence('{table}','id'),(SELECT max(id) FROM {table}));\n")
        if standalone:
            f.write('COMMIT;\nANALYZE;\n')


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('--config', type=Path, default=ROOT / 'data/generation_config.json')
    p.add_argument('--output', type=Path, default=ROOT / 'data/generated/seed.sql')
    p.add_argument('--within-transaction', action='store_true', help='Подготовить данные для уже открытой транзакции')
    a = p.parse_args()
    generate(json.loads(a.config.read_text()), a.output, standalone=not a.within_transaction)
