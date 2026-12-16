"""What differs between PostgreSQL, MySQL and MongoDB: the console, the reset, the log, the statistics of a load run."""
from __future__ import annotations

import json
import logging
from abc import ABC, abstractmethod
from typing import Any

from . import docker, services, shell
from .errors import PolyError

log = logging.getLogger("poly.engines")
DATABASE = "polygon"
TOP = 15                             # statements in the statistics


class Engine(ABC):
    """One DB engine. All commands run inside its container: no client has to be installed on this machine."""
    name: str

    def _exec(self, *command: str) -> str:
        return shell.run(docker.exec_in(self.name, *command)).out

    @abstractmethod
    def shell_command(self) -> list[str]:
        """An interactive console in the database `polygon`."""

    @abstractmethod
    def reset(self) -> None:
        """An empty database `polygon`."""

    def log_command(self, follow: bool) -> list[str]:
        return docker.compose([self.name], "logs", "--tail", "200", *(["-f"] if follow else []), self.name)

    @abstractmethod
    def describe(self) -> str:
        """The version and the settings that matter for a comparison of two runs."""

    @abstractmethod
    def start_statistics(self) -> Any:
        """Forgets the statistics so far. What it returns is given to `statistics`."""

    @abstractmethod
    def statistics(self, before: Any) -> dict:
        """{"calls": statements since the start, "note": what is counted, "top": [{query, calls, total_ms, mean_ms, rows}]}"""


class Postgres(Engine):
    name = "postgres"
    INIT = "/docker-entrypoint-initdb.d/00-init.sql"

    def psql(self, sql: str, database: str = DATABASE) -> str:
        """The rows of a statement, unaligned."""
        return self._exec("psql", "-qAt", "-U", "polygon", "-d", database, "-v", "ON_ERROR_STOP=1", "-c", sql).strip()

    def create(self, database: str) -> None:
        self.psql(f"CREATE DATABASE {database}", "postgres")
        self._exec("psql", "-q", "-U", "polygon", "-d", database, "-v", "ON_ERROR_STOP=1", "-f", self.INIT)

    def copy(self, source: str, target: str) -> None:
        """Nobody may be connected to the source."""
        self.psql(f"CREATE DATABASE {target} TEMPLATE {source}", "postgres")

    def rename(self, old: str, new: str) -> None:
        self.psql(f"ALTER DATABASE {old} RENAME TO {new}", "postgres")

    def drop(self, database: str) -> None:
        self.psql(f"DROP DATABASE IF EXISTS {database} WITH (FORCE)", "postgres")

    def databases(self, like: str) -> list[str]:
        return self.psql(f"SELECT datname FROM pg_database WHERE datname LIKE '{like}' ORDER BY 1", "postgres").split()

    def shell_command(self, database: str = DATABASE) -> list[str]:
        return docker.exec_in(self.name, "psql", "-U", "polygon", "-d", database, interactive=True)

    def reset(self) -> None:
        self.drop(DATABASE)
        self.create(DATABASE)

    def describe(self) -> str:
        return self.psql("""SELECT string_agg(name || '=' || setting, ' ' ORDER BY name) FROM pg_settings
            WHERE name IN ('shared_buffers', 'work_mem', 'effective_cache_size', 'max_connections', 'server_version')""")

    def start_statistics(self) -> None:
        self.psql("SELECT pg_stat_statements_reset()")

    def pages_read(self, database: str) -> int:
        """Pages of 8 KB that the statements in this database have read so far, from the cache or the disk: the work they were,
        however fast the machine is. Only the difference of two calls means something."""
        return int(self.psql(f"""
            SELECT coalesce(sum(shared_blks_hit + shared_blks_read + local_blks_hit + local_blks_read + temp_blks_read), 0)
            FROM pg_stat_statements WHERE dbid = (SELECT oid FROM pg_database WHERE datname = '{database}')"""))

    def statistics(self, before: None) -> dict:
        return json.loads(self.psql(f"""
            WITH s AS (SELECT * FROM pg_stat_statements WHERE dbid = (SELECT oid FROM pg_database WHERE datname = '{DATABASE}')
                         AND query NOT LIKE '%pg_stat_statements%')
            SELECT json_build_object('calls', (SELECT coalesce(sum(calls), 0) FROM s),
              'note', 'pg_stat_statements; BEGIN/COMMIT count as statements',
              'top', (SELECT json_agg(t) FROM (
                SELECT left(query, 400) AS query, calls, round(total_exec_time::numeric, 1) AS total_ms,
                       round(mean_exec_time::numeric, 3) AS mean_ms, rows
                FROM s ORDER BY total_exec_time DESC LIMIT {TOP}) t))"""))


class MySQL(Engine):
    name = "mysql"
    SLOW_LOG = "/var/lib/mysql/slow.log"
    DIGESTS = "performance_schema.events_statements_summary_by_digest"

    def _root(self, sql: str) -> str:
        return self._exec("mysql", "-uroot", "-proot", "-N", "-e", sql).strip()

    def shell_command(self) -> list[str]:
        # utf8mb4 explicitly: without a locale in the container the client falls back to latin1, and comparisons of
        # non-ASCII text give wrong answers (josé = jose → 0 under ai_ci)
        return docker.exec_in(self.name, "mysql", "--default-character-set=utf8mb4", "-upolygon", "-ppolygon", DATABASE, interactive=True)

    def reset(self) -> None:
        self._root(f"DROP DATABASE IF EXISTS {DATABASE}; CREATE DATABASE {DATABASE}; TRUNCATE {self.DIGESTS}")

    def log_command(self, follow: bool) -> list[str]:
        return docker.exec_in(self.name, "tail", "-n", "200", *(["-f"] if follow else []), self.SLOW_LOG)

    def describe(self) -> str:
        return self._root("SELECT CONCAT('innodb_buffer_pool_size=', @@innodb_buffer_pool_size, ' max_connections=', @@max_connections, "
                          "' version=', @@version)")

    def start_statistics(self) -> None:
        self._root(f"TRUNCATE {self.DIGESTS}")

    def statistics(self, before: None) -> dict:
        return json.loads(self._exec("mysql", "-uroot", "-proot", "-N", "--raw", "-e", f"""
            SELECT JSON_OBJECT('calls', (SELECT COALESCE(SUM(COUNT_STAR), 0) FROM {self.DIGESTS} WHERE SCHEMA_NAME = '{DATABASE}'),
              'note', 'performance_schema digests; rows = rows examined',
              'top', (SELECT JSON_ARRAYAGG(JSON_OBJECT('query', LEFT(DIGEST_TEXT, 400), 'calls', COUNT_STAR,
                        'total_ms', ROUND(SUM_TIMER_WAIT / 1e9, 1), 'mean_ms', ROUND(AVG_TIMER_WAIT / 1e9, 3), 'rows', SUM_ROWS_EXAMINED))
                      FROM (SELECT * FROM {self.DIGESTS} WHERE SCHEMA_NAME = '{DATABASE}' ORDER BY SUM_TIMER_WAIT DESC LIMIT {TOP}) d))"""))


class Mongo(Engine):
    name = "mongo"

    def _eval(self, script: str) -> str:
        return self._exec("mongosh", "--quiet", DATABASE, "--eval", script).strip()

    def shell_command(self) -> list[str]:
        return docker.exec_in(self.name, "mongosh", "--quiet", DATABASE, interactive=True)

    def reset(self) -> None:
        self._eval("db.dropDatabase()")

    def describe(self) -> str:
        return self._eval('const s = db.serverStatus(); '
                          'print("version=" + s.version + " wiredTiger.cache=" + s.wiredTiger.cache["maximum bytes configured"])')

    def start_statistics(self) -> dict:
        """The counters of operations cannot be reset: the numbers now, to be subtracted later."""
        return json.loads(self._eval("""
            db.setProfilingLevel(0); db.system.profile.drop(); db.setProfilingLevel(1, { slowms: 20 });
            const o = db.serverStatus().opcounters;
            print(JSON.stringify(Object.fromEntries(Object.entries(o).map(([k, v]) => [k, Number(v)]))))"""))

    def statistics(self, before: dict) -> dict:
        return json.loads(self._eval(f"""
            const b = {json.dumps(before)}, a = db.serverStatus().opcounters;
            const calls = ["query", "getmore", "insert", "update", "delete", "command"]
              .reduce((sum, k) => sum + (Number(a[k]) - Number(b[k])), 0);
            const top = db.system.profile.aggregate([
              {{ $group: {{ _id: {{ ns: "$ns", op: "$op", plan: "$planSummary" }}, calls: {{ $sum: 1 }}, total_ms: {{ $sum: "$millis" }},
                          rows: {{ $sum: "$docsExamined" }} }} }}, {{ $sort: {{ total_ms: -1 }} }}, {{ $limit: {TOP} }}]).toArray()
              .map(t => ({{ query: `${{t._id.op}} ${{t._id.ns}} ${{t._id.plan || ""}}`, calls: t.calls, total_ms: t.total_ms,
                           mean_ms: t.total_ms / t.calls, rows: t.rows }}));
            db.setProfilingLevel(0);
            print(JSON.stringify({{ calls, top, note: "opcounters (commands such as aggregate included); only operations slower than "
                                  + "20 ms are listed (profiler level 1); rows = docs examined" }}))"""))


POSTGRES = Postgres()
ENGINES: dict[str, Engine] = {engine.name: engine for engine in (POSTGRES, MySQL(), Mongo())}


def running() -> Engine:
    """The engine that runs now."""
    return ENGINES[services.need(services.DB).name]


def postgres() -> Postgres:
    """PostgreSQL, for the incidents: they need this one."""
    if not services.is_running(services.ALL["postgres"]):
        raise PolyError("PostgreSQL is not running: ./poly db up postgres")
    return POSTGRES
