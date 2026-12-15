# 01 — Profiles and registration

> **Theme:** Kadr social network · **Level:** 2/5 · **DB:** your choice (postgres / mysql / mongo)

## The story

Kadr is launching its MVP. The mobile team needs sign-up, profiles and people search,
the content team needs to manage the reference data: countries, languages and the interest tree.
The contract is agreed: [`contract/openapi.yaml`](contract/openapi.yaml). The data in
[`fixtures/`](fixtures/) is a dump of the reference data from a spreadsheet. **What tables or
collections it lives in is up to you.**

## What to do

1. Pick a DB and start the lab: `./poly start social/01 postgres` (or `mysql` / `mongo`).
2. Design the schema for the contract. Before you write code, answer for yourself:
   - how do you guarantee username uniqueness **without regard to case**, while still returning it as typed?
   - what happens to uniqueness when a user is deleted **but can be restored**?
   - how do you store the interest tree so that you can (a) build the path to the root,
     (b) find the whole subtree, (c) move a subtree to another parent?
   - where do you keep the **order** of the user's languages?
3. Write the service in any language. Requirements:
   - listens on `http://localhost:8080` (or set `POLY_APP_URL`), answers `GET /health`;
   - connection string: `./poly db url`.
4. Go step by step with `./poly check` (or keep `./poly watch` open). Make a step green, commit, take the next one.
   The reference data is loaded **through your API** right before the step that needs it
   (`PUT /countries/{code}`, `PUT /languages/{code}`, `POST /interests`).
5. When all steps are green — `./poly solve social/01`.

Where to put your code: your own git repo in `solutions/` (see the root README, "Where to write code").

## Steps

| # | Step | What to do | Reference data loaded before it |
|---|---|---|---|
| 1 | health | `GET /health` → 200, connect to the DB | — |
| 2 | reference | countries and languages: upsert via `PUT`, lists | `countries.json`, `languages.json` |
| 3 | interests | the tree: depth ≤ 3, path, moving a subtree, cycles | `interests.json` |
| 4 | register | registration and profile, case-insensitive username | — |
| 5 | update | partial update, atomic failures | — |
| 6 | delete | deletion and restore | — |
| 7 | search | filters, interest subtree, literal `q`, cursor | — |
| 8 | race | the same username or email registered by 16 people at once | — |

The steps and their tests are in [`lab.yaml`](lab.yaml).

## Things the contract is strict about (read it before designing)

- `Alice` and `alice` are one user, but the response shows `Alice` as it was typed.
- Deleting an account **frees username and email immediately**, yet the account can be restored for 30 days,
  as long as nobody has taken them.
- Every `id` is a **UUID**. Stage 2 (from lab 02) imports history with its own ids, so choose the key type now.
- An interest that a user points to cannot be deleted — **including deleted users who can still be restored**.
- Interest tree: at most 3 levels; a move takes the whole subtree with it; cycles are forbidden.
- Search by interest includes its subtree; `q` is a literal prefix (`_` and `%` are not wildcards).
- Pagination is a cursor, not an offset: a new user must not shift the page being read.
- A failed request (422/409) **changes nothing**, not even partially.

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract, validation, uniqueness, deletion and restore, tree, search, pagination, parallel registrations (~300 requests, 8 steps) | ready: `./poly check` |
| 2 — Volume and concurrency | 1M users with skew (half of them in 3 countries, "popular" interests), bulk import from the legacy system, load in steps with a report (no thresholds) | planned |

## Useful commands

```bash
./poly db shell                 # psql / mysql / mongosh
./poly db reset                 # start from an empty DB
./poly db logs                  # slow queries and plans (auto_explain / slow log)
./poly test social/01 -v        # with full requests and responses
./poly test social/01 --no-seed # without reloading reference data
```

The tests are idempotent: each run uses its own `run` suffix, so they can be repeated without `reset`.
