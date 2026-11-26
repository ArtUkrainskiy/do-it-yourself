# sqlpolygon

A practice ground for **designing and optimising databases from an API contract**.

You are given an API contract (JSON in and out), raw reference data, and a request flow. You:
design the DB → write a thin service (CRUD) → pass the contract tests → survive the load →
profile and optimise. The same tasks can be solved on **PostgreSQL, MySQL or MongoDB** and compared.

Not a beginner course: it assumes you already write SQL. Built for practice and interview prep.

## Quick start

All you need is **Docker** (with Compose v2) and **bash**. Hurl, the seeding scripts and the DBs run in containers;
nothing else to install. Windows: run it from WSL2.

```bash
git clone git@github.com:ArtUkrainskiy/do-it-yourself.git && cd do-it-yourself

./poly setup postgres                # once: checks the environment, pulls the DB image + tools, creates .env
./poly start social/01               # starts the DB and shows the task
```

`setup` without arguments takes the DB from `POLY_DB` (postgres by default), `setup all` pulls all three.
You can switch DBs at any time: `./poly start social/01 mysql` pulls the missing image itself.

Then write the service in any language at `http://localhost:8080` (`GET /health` → 200),
connecting to the DB with the string `./poly start` printed, and run:

```bash
./poly test social/01                # load reference data through your API + contract tests
./poly solve social/01               # walkthrough and interview questions — LAST
```

Where to put your code: `solutions/` (it is in `.gitignore`) or a separate repo.

## Themes

| Theme | Level | Status |
|---|---|---|
| [Kadr social network](tracks/social/) | from simple to medium | lab 01 ready (stage 1) |
| Ticket booking | from medium to hard | planned |
| Marketplace (a ready-made system to improve) | expert | planned |

The plan and the open questions are in [BACKLOG.md](BACKLOG.md).

## Commands

```
./poly start <lab> [db]      start the DB and show the task
./poly setup [db|all]        prepare the environment (images of the chosen DB or all)
./poly doctor                check the environment
./poly uninstall             remove everything: containers, DB data, images (with confirmation)
./poly db up|down|status|url|shell|reset|logs
./poly labs                  list of labs
./poly test <lab> [-v]       contract tests
./poly seed <lab>            only load the reference data
./poly solve <lab>           walkthrough
```

`./poly help` is the full reference. Settings (ports, default DB, the service URL) are in `.env`;
the template is `.env.example`.

## How it is built

```
poly, bin/poly           the runner
infra/compose.yml        PostgreSQL 17 / MySQL 8.4 / MongoDB 8.0 (replica set), equal CPU/RAM limits
infra/db/*               configs: pg_stat_statements + auto_explain, slow log + performance_schema, profiler
tools/seed.py            loads reference data through the lab's API (the schema is yours, the harness does not know it)
tracks/<theme>/<lab>/
  README.md              the task
  contract/openapi.yaml  the contract
  fixtures/              raw reference data + seed.json (which requests load it)
  tests/stageN/*.hurl    contract tests (black box over HTTP)
  walkthrough.md         walkthrough by DB + interview questions
```

The tests do not look at your schema. They check behaviour: correctness, integrity
(attempts to break the data through the API), and in later stages, budgets under load.

## Ports and access

| What | Address | Setting in `.env` |
|---|---|---|
| PostgreSQL | `127.0.0.1:15432` | `POLY_PG_PORT` |
| MySQL | `127.0.0.1:13306` | `POLY_MYSQL_PORT` |
| MongoDB | `127.0.0.1:17017` | `POLY_MONGO_PORT` |
| your service | `http://localhost:8080` | `POLY_APP_URL` |

Login/password `polygon` / `polygon`, database `polygon`. One engine runs at a time
(`./poly db up mysql` stops postgres); the data of each is kept in its own volume between runs.

On Linux, test containers use `--network host`. On macOS/Windows they reach the service via
`host.docker.internal`, so there **the service must listen on `0.0.0.0`**, not on `127.0.0.1`.

## Removing everything

```bash
./poly uninstall                 # containers, volumes with DB data, network and polygon images (the size is shown before removing)
./poly uninstall --keep-images   # only containers and data, keep images for a quick restart
```

It shows the list and asks for confirmation (`--yes` skips it). It only touches what belongs to the polygon.
An image that another project's container uses is skipped. Delete the repo folder by hand.

