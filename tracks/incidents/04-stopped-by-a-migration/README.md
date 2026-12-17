# 04 — A migration stopped the service

> **Level:** 4/5 · **Given:** a service in Python, PostgreSQL; version 2.3 runs, your code is the release 2.4
> · **Needs:** nothing, no other lab

## The ticket

> **Release 2.4 rolled back, the app was down** · priority: high, the release is wanted today
>
> On call, 11:07: "Release 2.4 started at 11:05. Five seconds later nothing opened any more, not even in 2.3, which nobody had touched. The database does nothing: CPU 2%."
>
> The author of the release: "The migration adds one column. On staging it takes 2 ms, I have just tried it again."
>
> On call, 11:09: "I killed the container with 2.4. It did not help. A minute later everything worked by itself, so at 11:20 we started 2.4 once more. The same
> minute, but this time we waited and it came up."
>
> Support: "And from then on, until you took it back, some people could not publish anything, and the others could."
>
> Analysts: "Was that you? We only read. Our report runs every day at eleven, and we need it to finish."
>
> Product: "2.4 is the list *What people talk about*. It is announced for tonight. Not at night, please: our users live in all time zones."

## What to do

1. `./poly start incidents/04`: version 2.3 serves people on port 8080. Then `./poly reproduce`: a working day, with your release in the middle of it.
2. While it runs, look at the database. Best on a dashboard (`./poly monitor up`, then http://localhost:13000/d/postgres) or in `./poly app shell`:
   who waits, for what, and **who is the first one in the queue**? `pg_blocking_pids(pid)` next to `pg_stat_activity` tells you.
3. Answer before you write code:
   - the report only reads, and so do most people. Why do they wait for each other?
   - it is 11:06, and you are on call. What do you stop, and how, so that people can work again? Try it during a `./poly reproduce`;
   - the `ALTER TABLE` takes 2 ms. What else does the migration do, and which locks does it hold meanwhile?
   - 2.3 and 2.4 run side by side for a while. What does 2.3 do with a schema that it does not know?
4. Read [the promises](contract/openapi.yaml) and repair the release in `solutions/incidents/04-stopped-by-a-migration/`.
5. `./poly check`, `./poly reproduce`, then `./poly solve incidents/04`.

## The service

```
kadr/db.py                           the connection pool, transactions, and migrate(): runs when the service starts, before it listens
migrations/003_last_activity.sql     the migration of 2.4
kadr/posts.py                        posts, likes, comments, and the new GET /posts/active
kadr/users.py, kadr/main.py          profiles; HTTP: routes, errors, the access log
```

400,000 posts, 800,000 comments. What is new in 2.4:
`diff -ru tracks/incidents/04-stopped-by-a-migration/production solutions/incidents/04-stopped-by-a-migration`.

You may change everything in 2.4 except the API, the way it migrates included: several files, another `migrate()`, work after the start. You cannot change
2.3 (`production/`): it is what runs, and it has to go on until the last person has left it. The report belongs to somebody else: it may not be cut off.

## What is checked

Steps 1 and 2 each start with a fresh copy of the database from before the release. Step 3 continues on the database from step 2.

| # | Step | What |
|---|---|---|
| 1 | contract | the release on a quiet night: the new list works, the old posts are in the right place |
| 2 | rollout | 60 s of a working day; after 5 s the report starts (20 s), after 8 s your release. No errors, 99% of the answers within a second, the report finishes |
| 3 | versions | posts and comments through 2.3 while 2.4 runs: 2.4 knows them |

2.4 may take its time: it has to answer two minutes after the load at the latest. If its process ends with an error it is started again, up to 10 times, as an
orchestrator does it. Once 2.4 answers, the runner gives it five seconds to show the last activity of the posts published or
commented on during the load. This includes posts that a client publishes and then comments on through 2.3.

## Useful commands

```bash
./poly app restart      # your release on a quiet night: a fresh database, 2.3 on :8080, 2.4 on :18082
./poly app logs 2 -f    # the log of 2.4 (without the 2: of 2.3)
./poly app shell        # psql
```
