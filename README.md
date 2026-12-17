# Tests are green

[![CI](https://github.com/ArtUkrainskiy/testsaregreen/actions/workflows/ci.yml/badge.svg)](https://github.com/ArtUkrainskiy/testsaregreen/actions/workflows/ci.yml)

A practice ground for **designing and optimising databases from an API contract**.

You are given an API contract (JSON in and out), raw reference data, and a request flow. You:
design the DB → write a thin service (CRUD) → pass the contract tests → survive the load →
profile and optimise. The same tasks can be solved on **PostgreSQL, MySQL or MongoDB** and compared.

Not a beginner course: it assumes you already write SQL. Built for practice and interview prep.

## Quick start

All you need is **Docker** (with Compose v2) and **Python 3.9+** (only its standard library). Hurl, the seeding scripts and the DBs run in containers;
nothing else to install. Windows: run it from WSL2.

```bash
git clone https://github.com/ArtUkrainskiy/testsaregreen.git && cd testsaregreen

./poly setup postgres                # once: checks the environment, pulls the DB image + tools, creates .env
./poly start social/01               # starts the DB and shows the task
```

`setup` without arguments takes the DB from `POLY_DB` (postgres by default), `setup all` pulls all three.
`poly` is short for *polygon*, the practice ground; `./poly help` lists all commands.
You can switch DBs at any time: `./poly start social/01 mysql` pulls the missing image itself.

Then write the service in any language at `http://localhost:8080` (`GET /health` → 200),
connecting to the DB with the string `./poly start` printed.

## Working on a lab: step by step

A lab is split into steps (`lab.yaml`): the service is up → countries and languages → the interest tree →
registration → … You make one step green, commit, move on. Day to day you need one command:

```bash
./poly check                         # which steps are green, what is broken, what to do next
```

```
social/01-profiles Profiles and registration · db postgres · service http://localhost:8080

  ✓ 1 health     The service is up          1 req
  ✓ 2 reference  Countries and languages    9 req
  ✗ 3 interests  The interest tree          ← you are here
  · 4 register   Registration and profile
  ...

error: Assert failure
  --> tracks/social/01-profiles/tests/stage1/12-interests.hurl:12:0
  ...
Step 3 The interest tree: At most 3 levels, path to the root, a move takes the subtree, cycles are a 422.
```

- every run re-checks all the previous steps: a regression is visible at once;
- the steps after the first red one are not run; `./poly check -v` shows full requests and responses;
- when a new step turns green, `check` offers to commit your code: `social/01-profiles · step 2/8 reference ✓`.
  That history is also your progress;
- the reference data a step relies on is loaded through your API right before it (countries and
  languages before the reference step, and so on).

Or keep `./poly watch` open in a terminal pane: it re-runs `check` when your service restarts or your code
changes (`r` re-run, `c` commit, `q` quit). The lab is remembered by `./poly start`; to check another one,
pass it: `./poly check social/02`.

At the end: `./poly solve social/01` — the walkthrough and interview questions. Read it LAST.
`./poly test social/01` runs all the contract tests at once, without steps.

### Where to write code

In **your own git repo inside `solutions/`** (the folder is in the polygon's `.gitignore`):

```bash
git clone git@github.com:<you>/my-testsaregreen-solutions.git solutions   # or: mkdir solutions && git -C solutions init
```

The commits after green steps go there. One repo for everything is fine — say, a folder per theme and DB
(`solutions/social-postgres/`). Another place: set `POLY_SOLUTION_DIR` in `.env`.
Automatic commits require that directory itself to be the root of your Git repository.

### JetBrains

Open the polygon root as the project: `solutions/` is picked up as a second git root. Ready-made run
configurations are in `.run/` (the "testsaregreen" folder in the Run menu): `poly check`, `poly check -v`, `poly watch`,
`poly db up / shell / reset`. Paths in the errors (`tracks/.../12-interests.hurl:12`) are clickable.

## Monitoring

Optional, next to any lab: `./poly monitor up` starts Prometheus and Grafana with dashboards for the running DB and the machine,
`./poly monitor up --telemetry` also takes the traces and logs of your service (OpenTelemetry, Jaeger, Loki). On a big project you find the
slow statement on a dashboard and the slow call in a trace; `EXPLAIN` comes last. How to connect your service and where to look:
[infra/monitoring/README.md](infra/monitoring/README.md).

## Themes

| Theme | Level | Status |
|---|---|---|
| [Kadr social network](tracks/social/) | from simple to medium | labs 01–08 ready (stage 1: correctness); stage 2 (volume and load) for 02, 03, 04 |
| [Incidents](tracks/incidents/) | medium | a ready-made service to repair, no other lab needed: 01 an external call froze the app, 02 counters drift under load, 03 the feed is slow after a release, 04 a migration stopped the service |
| Ticket booking | from medium to hard | later |
| Marketplace (a ready-made system to improve) | expert | later |

The plan and the open questions are in [BACKLOG.md](BACKLOG.md) (the author's working notes, in Russian).

## Commands

Commands that change the running database or depend on a consistent dataset take a lock in `.poly/`.
While an import runs, a second import, a reset or a check in this workspace will stop with a message.
Press `r` in `./poly watch` to retry after the import finishes.

```
./poly start <lab> [db]
                             start what the lab needs and show the task
./poly stop [--wipe]         stop everything (data is kept; --wipe deletes it)
./poly status                what is running and how to connect
./poly setup [service|all]   prepare the environment (images of the chosen services or all)
./poly doctor                check the environment
./poly uninstall             remove everything: containers, DB data, images (with confirmation)
./poly db up|down|status|url|shell|reset|logs
./poly db down --wipe        delete only the running DB's volume (including incident databases on PostgreSQL)
./poly cache|queue up|down|url|shell|reset
./poly mock up|down|url|logs|mode|reset   mocks of external systems (push gateway, search cluster)
./poly monitor up|down|status   optional: Prometheus, Grafana, dashboards; --telemetry: traces and logs of your service
./poly check [-v]            step by step: what is green, what is next, commit on a new green step
./poly check --all           this lab and all the labs before it: did anything break?
./poly verify                stage 2: are the answers right on the imported data, before and after a load?
./poly reproduce | app | hint   incidents: show the problem, the given service, the next hint
./poly watch                 the same, re-run on service restart or code change
./poly labs                  list of labs
./poly test <lab> [-v]       all contract tests at once
./poly seed <lab>            only load the reference data
./poly solve <lab> [--stage 2]   walkthrough
```

Something is wrong with the runner itself? `./poly --debug <command>` shows every command it runs; the same is always
written to `.poly/log/poly.log`. More: [runner/README.md](runner/README.md).

`./poly help` is the full reference. Settings (ports, default DB, the service URL) are in `.env`;
the template is `.env.example`.

## How it is built

```
poly, runner/            the runner, in Python; how it works and how to debug it: runner/README.md
infra/compose.yml        PostgreSQL 17 / MySQL 8.4 / MongoDB 8.0 (replica set), equal CPU/RAM limits;
                         a cache, Valkey 8; a queue, Redpanda (Kafka API)
infra/db/*               configs: pg_stat_statements + auto_explain, slow log + performance_schema, profiler
infra/monitoring/        optional: Prometheus, Grafana and its dashboards, the OpenTelemetry collector
tools/mocks/push.py      a mock push gateway: records every call, fails on command (`poly mock mode`)
tools/mocks/search.py    a mock search cluster: versioned documents, fails on command
tests/                   tests of the polygon itself: python3 -m unittest discover tests
tools/seed.py            loads reference data through the lab's API (the schema is yours, the harness does not know it)
tracks/<theme>/<lab>/
  README.md              the task
  lab.yaml               steps: which tests and which reference data each one needs;
                         `requires:` what to start besides the DB; [files] in brackets run in parallel
                         @fanout checks all 60 feeds on one deadline; @scheduled:file checks the timestamps in Hurl's report
  contract/openapi.yaml  the contract
  fixtures/              raw reference data + seed.json (which requests load it)
  tests/stageN/*.hurl    contract tests (black box over HTTP)
  walkthrough.md         walkthrough by DB + interview questions
```

The tests do not look at your schema. They check behaviour: correctness and integrity (attempts to break the data
through the API). Stage 2 of a lab adds volume: years of generated history imported through your API, load in
steps, and a report to compare your own runs — no thresholds to pass (see the lab's README).

## Ports and access

| What | Address | Setting in `.env` |
|---|---|---|
| PostgreSQL | `127.0.0.1:15432` | `POLY_PG_PORT` |
| MySQL | `127.0.0.1:13306` | `POLY_MYSQL_PORT` |
| MongoDB | `127.0.0.1:17017` | `POLY_MONGO_PORT` |
| Valkey (Redis protocol) | `redis://127.0.0.1:16379` | `POLY_VALKEY_PORT` |
| Redpanda (Kafka protocol) | `127.0.0.1:19092` | `POLY_KAFKA_PORT` |
| Push gateway (mock) | `http://127.0.0.1:18090/push` | `POLY_PUSH_PORT` |
| Search cluster (mock) | `http://127.0.0.1:18091/docs` | `POLY_SEARCH_PORT` |
| Grafana, Prometheus, Jaeger, OTLP (optional) | `http://localhost:13000`, `:19090`, `:16686`, `:4318` | `POLY_GRAFANA_PORT`, … |
| your service | `http://localhost:8080` | `POLY_APP_URL` |

Login/password `polygon` / `polygon`, database `polygon`. One DB runs
at a time (`./poly db up mysql` stops postgres); the data of each DB and queue is kept in its own volume between
runs. The cache keeps nothing: it starts empty and evicts when full (64 MB).

On Linux, test containers use `--network host`. On macOS/Windows they reach the service via
`host.docker.internal`, so there **the service must listen on `0.0.0.0`**, not on `127.0.0.1`.

## Removing everything

```bash
./poly uninstall                 # containers, volumes with DB data, network and polygon images (the size is shown before removing)
./poly uninstall --keep-images   # only containers and data, keep images for a quick restart
```

It shows the list and asks for confirmation (`--yes` skips it). It only touches what belongs to the polygon.
Volumes must appear in the Compose configuration and carry the project's Compose label. An unlabelled volume
from an older restore is kept. Back it up before moving its data to a Compose-managed volume.
An image that another project's container uses is skipped. Delete the repo folder by hand.

## License

[MIT](LICENSE)
