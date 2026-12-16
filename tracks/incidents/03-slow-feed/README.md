# 03 — The feed is slow since Monday

> **Level:** 3/5 · **Given:** a service in Python, PostgreSQL with 800,000 posts (400 MB; the first start takes about half a minute)
> · **Needs:** nothing, no other lab

## The ticket

> **The feed takes seconds** · priority: high · since Monday, release 1.14
>
> Support: "It is slow for everyone, and worst in the morning. Profiles have become slower too, but nobody complains about those."
>
> The developer of 1.14: "On staging everything answers in 10 ms. All tests are green. It must be the infrastructure."
>
> On call, Monday: "Restarted the service: no change. No errors in the log. The database is at 100% CPU."
>
> On call, Tuesday: "I think it is the new *mute an author*: that subquery runs for every post. Can we take it out?"
>
> Product: "No. And we cannot go back to 1.13: people have already muted each other. All of [1.14](service/CHANGELOG.md) stays."

## What to do

1. `./poly start incidents/03`, then `./poly reproduce`: four kinds of readers open their feeds, one request a second. Who waits longest? The
   numbers are from a quiet hour; what do they mean for a Monday morning?
2. Do not read the code yet. Ask the database what it spends its time on (below). Write down the **three** most expensive statements and what each
   costs per call and in total.
3. Is the colleague right about muting? Find evidence for or against it, not an opinion.
4. Before every repair, write down which number will change and by how much. Repair one thing, measure, then the next one.
5. Repair it in `solutions/incidents/03-slow-feed/`: indexes in a migration (`migrations/003_….sql`), queries in the code.
6. `./poly check`, then `./poly solve incidents/03`.

## Ask the database

```bash
./poly app shell            # psql in the database of the service
```

```sql
SELECT pg_stat_statements_reset();          -- then ./poly reproduce in another terminal, then:
SELECT calls, round(mean_exec_time::numeric, 1) AS mean_ms, round(total_exec_time) AS total_ms, query
FROM pg_stat_statements
WHERE dbid = (SELECT oid FROM pg_database WHERE datname = current_database())
ORDER BY total_exec_time DESC LIMIT 5;
```

`EXPLAIN (ANALYZE, BUFFERS) …` shows what one statement does. `./poly db logs` has the plans of everything slower than 200 ms, with the real
parameters.

Readers to try (`curl -H 'X-Viewer: user_6001' localhost:8080/feed`):

| Who | Follows |
|---|---|
| `user_10001` … `user_14800` | 50 authors |
| `user_5001` … `user_5020` | 3,000 authors |
| `user_6001` … `user_6200` | 3 authors who wrote their last posts long ago |
| `user_7001` … `user_7999` | nobody yet |

(Every tenth name is spelled `User_…`; since 1.14 that makes no difference.)

## The service

```
CHANGELOG.md        what came with 1.14
kadr/feed.py        the feed
kadr/posts.py       a post as the app gets it; likes
kadr/users.py       users, follows, mutes
kadr/db.py          the connection pool, transactions, migrations
kadr/main.py        HTTP: routes, errors, the access log
migrations/         the schema and the data
```

You may change everything except [the API](contract/openapi.yaml).

## What is checked

| # | Step | What |
|---|---|---|
| 1 | contract | everything of 1.14 works, and whatever happens is in the feed at once |
| 2 | ordinary | readers who follow 50 authors: the right posts, and at most 10,000 pages of the database read per request |
| 3 | others | the same for 3,000 authors, three silent ones, and nobody: at most 100,000 pages |
| 4 | load | 40 feeds and 20 profiles a second for 15 s: 95% within 500 ms, no errors (k6, capped); then an empty feed and an empty profile: at most 1,000 pages |

A page is 8 KB that a statement reads, from the cache or the disk (`shared_blks_hit + shared_blks_read` in `pg_stat_statements`, *Buffers* in
`EXPLAIN`). Why not milliseconds? A fast computer hides a bad query, a slow one spoils a good one; the pages are the same on both. The limits are
averages over the requests of the step, and they leave a right repair a lot of room. Do not reset `pg_stat_statements` while `./poly check` runs.
Close other heavy programs for step 4: its load measures your machine as well.
