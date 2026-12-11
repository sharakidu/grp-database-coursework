"""Установка схемы и синтетических данных в одной транзакции."""
import json
import subprocess
import sys
from tempfile import TemporaryDirectory
from pathlib import Path

from db import ROOT, sql


def upgrade_existing():
    # Переустанавливаем ровно два ограничения, когда учебная база ещё использует старые выражения.
    return (
        "SELECT to_regprocedure('operational.effective_calendar_period(timestamptz,timestamptz,timestamptz,timestamptz,boolean)') "
        'IS NULL AS grp_upgrade_calendar \\gset\n'
        '\\if :grp_upgrade_calendar\n'
        'ALTER TABLE operational.work_order DROP CONSTRAINT crew_calendar;\n'
        'ALTER TABLE operational.equipment_assignment DROP CONSTRAINT equipment_calendar;\n'
        + (ROOT / 'ddl/03_calendars.sql').read_text() + '\n\\endif\n'
        + (ROOT / 'functions/crew_snapshot.sql').read_text() + '\n'
    )


def install(database, *, reset=False):
    with TemporaryDirectory(prefix='grp-seed-') as directory:
        seed = Path(directory) / 'seed.sql'
        subprocess.run(
            [sys.executable, str(ROOT / 'data/generate.py'), '--output', str(seed), '--within-transaction'],
            cwd=ROOT, stdout=subprocess.DEVNULL, check=True,
        )
        paths = [
            *sorted((ROOT / 'ddl').glob('*.sql')),
            seed,
            *sorted((ROOT / 'functions').glob('*.sql')),
            *sorted((ROOT / 'mart').glob('*.sql')),
            ROOT / 'indexes/create_indexes.sql',
        ]
        statements = '\n'.join(
            path.read_text() + ('\nSET CONSTRAINTS ALL IMMEDIATE;\n' if path == seed else '')
            for path in paths
        )
        if reset:
            statements = 'DROP SCHEMA IF EXISTS mart CASCADE;\nDROP SCHEMA IF EXISTS operational CASCADE;\n' + statements
        else:
            statements = (
                "SELECT to_regclass('mart.v_well_quarterly') IS NOT NULL AS grp_ready \\gset\n"
                '\\if :grp_ready\n' + upgrade_existing() + '\\else\n'
                + statements + '\n\\endif\n'
            )
        # При READ COMMITTED проверка установленной схемы видит результат предыдущей установки после ожидания блокировки.
        script = (
            '\\set grp_installing on\nBEGIN;\n'
            "SELECT pg_advisory_xact_lock(183740528, 1);\n"
            + statements + '\nCOMMIT;\n'
        )
        sql(script, database=database)
        return json.loads(seed.with_name('manifest.json').read_text())
