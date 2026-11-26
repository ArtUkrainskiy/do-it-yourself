# 01 — Profiles and registration

> **Theme:** Kadr social network · **Level:** 2/5 · **DB:** your choice (postgres / mysql / mongo)

## The story

Kadr is launching its MVP. The mobile team needs sign-up, profiles and people search,
the content team needs to manage the reference data: countries, languages and the interest tree.
The contract is agreed: [`contract/openapi.yaml`](contract/openapi.yaml). The data in
[`fixtures/`](fixtures/) is a dump of the reference data from a spreadsheet. **What tables or
collections it lives in is up to you.**

## What to do

1. Pick a DB and start it: `./poly db up postgres` (or `mysql` / `mongo`).
2. Design the schema for the contract. Before you write code, answer for yourself:
   - how do you guarantee username uniqueness **without regard to case**, while still returning it as typed?
   - what happens to uniqueness when a user is deleted **but can be restored**?
   - how do you store the interest tree so that you can (a) build the path to the root,
     (b) find the whole subtree, (c) move a subtree to another parent?
   - where do you keep the **order** of the user's languages?
3. Write the service in any language. Requirements:
   - listens on `http://localhost:8080` (or set `POLY_APP_URL`), answers `GET /health`;
   - connection string: `./poly db url`.
4. Run it: `./poly test social/01`. The runner first loads the reference data **through your API**
   (`PUT /countries/{code}`, `PUT /languages/{code}`, `POST /interests`), then runs the contract tests.
5. Iterate until everything is green. Then — `./poly solve social/01`.

Where to put your code: wherever you like. `solutions/` in the repo root is in `.gitignore`.

## Things the contract is strict about (read it before designing)

- `Alice` and `alice` are one user, but the response shows `Alice` as it was typed.
- Deleting an account **frees username and email immediately**, yet the account can be restored for 30 days,
  as long as nobody has taken them.
- Reference data that a user points to cannot be deleted — **including deleted users who can still be restored**.
- Interest tree: at most 3 levels; a move takes the whole subtree with it; cycles are forbidden.
- Search by interest includes its subtree; `q` is a literal prefix (`_` and `%` are not wildcards).
- Pagination is a cursor, not an offset: a new user must not shift the page being read.
- A failed request (422/409) **changes nothing**, not even partially.

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract, validation, uniqueness, deletion and restore, tree, search, pagination (~140 requests) | ready: `./poly test social/01` |
| 2 — Volume and concurrency | 1M users with skew (half of them in 3 countries, "popular" interests), bulk import from the legacy system, parallel registration races, budgets for search and profile p95 | planned |

## Useful commands

```bash
./poly db shell                 # psql / mysql / mongosh
./poly db reset                 # start from an empty DB
./poly db logs                  # slow queries and plans (auto_explain / slow log)
./poly test social/01 -v        # with full requests and responses
./poly test social/01 --no-seed # without reloading reference data
```

The tests are idempotent: each run uses its own `run` suffix, so they can be repeated without `reset`.
