"""Установка схемы и синтетических данных в одной транзакции."""
import json
import subprocess
import sys
from tempfile import TemporaryDirectory
from pathlib import Path

from db import ROOT, sql


def upgrade_existing():
    # До объединения ключей скважины все выпуски содержали well_key.
    # Миграции и повторная загрузка витрины входят в транзакцию установки.
    def read(path):
        return (ROOT / path).read_text()

    return '\n'.join([
        r"""SELECT EXISTS (SELECT FROM information_schema.columns
            WHERE table_schema='mart' AND table_name='dim_well' AND column_name='well_key')
            AS legacy \gset
\if :legacy
DROP VIEW mart.v_well_quarterly;
SELECT NOT EXISTS (SELECT FROM pg_constraint
    WHERE conrelid='operational.work_order'::regclass
      AND conname IN ('work_order_schedule', 'work_order_periods')) AS original \gset
\if :original""",
        read('scripts/migrations/01_simplify.sql'),
        r"""\endif
SELECT NOT EXISTS (SELECT FROM information_schema.columns
    WHERE table_schema='mart' AND table_name='dim_crew' AND column_name='is_current')
    AS needs_flag \gset
\if :needs_flag""",
        read('scripts/migrations/02_crew_current.sql'),
        r'\endif',
        read('scripts/migrations/03_essential_checks.sql'),
        r"""SELECT data_type <> 'smallint' AS needs_ids FROM information_schema.columns
WHERE table_schema='operational' AND table_name='material_usage' AND column_name='id' \gset
\if :needs_ids""",
        read('scripts/migrations/05_smallint_ids.sql'),
        r'\endif',
        read('scripts/migrations/06_well_id.sql'),
        r'''\else
-- В выпуске с well_id повторный перенос ключей не нужен.
ALTER TABLE operational.work_order
    DROP CONSTRAINT work_order_reservation, DROP CONSTRAINT work_order_state,
    DROP CONSTRAINT work_order_periods, DROP CONSTRAINT work_order_acceptance;
\endif''',
        read('ddl/01_work_order.sql'),
        read('ddl/02_business_rules.sql'),
        read('ddl/03_comments.sql'),
        read('functions/crew_utilization.sql'),
        r'\if :legacy',
        read('ddl/03_calendars.sql'),
        r'\endif',
        # При повторном setup в источнике уже могут быть новые принятые наряды.
        read('functions/crew_snapshot.sql'),
        read('mart/03_load.sql'),
        read('mart/05_well_quarterly.sql'),
        'ANALYZE;',
        read('ddl/04_rules_comments.sql'),
    ])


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
        ]
        statements = '\n'.join(path.read_text() for path in paths) + '\nANALYZE;\n'
        if reset:
            statements = 'DROP SCHEMA IF EXISTS mart CASCADE;\nDROP SCHEMA IF EXISTS operational CASCADE;\n' + statements
        else:
            statements = (
                "SELECT to_regclass('mart.v_well_quarterly') IS NOT NULL AS grp_ready \\gset\n"
                '\\if :grp_ready\n' + upgrade_existing() + '\n\\else\n'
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
