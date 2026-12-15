"""The connection pool, transactions, migrations."""
import logging
import pathlib
from contextlib import contextmanager

import psycopg
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

from . import config

log = logging.getLogger("kadr.db")
MIGRATIONS = pathlib.Path(__file__).parent.parent / "migrations"

pool = ConnectionPool(
    config.DATABASE_URL,
    min_size=2,
    max_size=config.DB_POOL_SIZE,
    timeout=config.DB_POOL_TIMEOUT,
    kwargs={"row_factory": dict_row, "application_name": "kadr", "options": "-c statement_timeout=10s"},
    open=False,
)


@contextmanager
def transaction():
    """A cursor in a transaction: commit at the end, rollback on an exception."""
    with pool.connection() as conn, conn.cursor() as cur:
        yield cur


def migrate():
    """Applies migrations/*.sql that have not been applied yet, in the order of their names."""
    # several copies of the service may start at once: the lock first, then the transaction that looks what is done
    with psycopg.connect(config.DATABASE_URL, autocommit=True) as lock, transaction() as cur:
        lock.execute("SELECT pg_advisory_lock(1)")
        cur.execute("SET LOCAL statement_timeout = 0")
        cur.execute("CREATE TABLE IF NOT EXISTS migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())")
        cur.execute("SELECT name FROM migrations")
        done = {r["name"] for r in cur.fetchall()}
        for f in sorted(MIGRATIONS.glob("*.sql")):
            if f.name in done:
                continue
            log.info("migration %s", f.name)
            cur.execute(f.read_text())
            cur.execute("INSERT INTO migrations (name) VALUES (%s)", (f.name,))
