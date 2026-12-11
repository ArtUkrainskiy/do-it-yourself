# 07 — Walkthrough: 24-hour stories

> Status: the tests pass on reference implementations for PostgreSQL 17, MySQL 8.4 and MongoDB 8.0 (and the
> lab 01–06 tests stay green on them), and catch the typical mistakes (checked by breaking the references on
> purpose: 11 mistakes, all caught). The claims marked ✔ were checked live (2026-12-11). Waiting for the author's
> review.

Read this **after** the lab is green. There is more than one right answer; here are the decisions and the
traps behind them.

## 1. Expired is a filter, not a delete

"A story lives 24 hours" tempts you to delete it at hour 24 — a cron job, a TTL index, a timer per story. But
the contract says it disappears **on time**, and none of those are on time:

- a cron job every minute leaves a story visible for up to a minute too long;
- the MongoDB TTL monitor wakes up once every 60 seconds (`ttlMonitorSleepSecs`) ✔ and deletes in the
  background — under load it falls further behind; a document outlives `expireAfterSeconds` by that much;
- a timer per story is lost when the process restarts.

So "active" is a condition in every query: `published_at <= now() < published_at + 24 h`. Deleting the old
rows is a **separate** job, and it can be late as much as it likes — nobody sees those rows anyway. The test
`expiry` publishes a story 23:59:50 ago and watches it vanish; with a filter, it vanishes on the exact second.

Why keep the row at all after 24 hours? Because the contract keeps the viewers for 48 hours. The cleanup is
`published_at < now() - 48 h`.

**Which index.** `stories (author_id, published_at)`: for one author it is a short range scan over the last
day; `now() - 24 h` is a constant for the planner, so it works. An index on `expires_at` alone would not help
"stories of these authors".

### How to get rid of the old rows

| | How | Cost |
|---|---|---|
| `DELETE … WHERE published_at < now() - 48h` | one query a minute | every row is a WAL record (PG) / undo + redo (InnoDB), index entries to clean, vacuum / purge behind it. Millions a day — a constant background load |
| **Partitions by day** (PG, MySQL) | `DROP` / `DETACH` the partition older than 2 days | a metadata operation: no per-row work, no bloat |
| **TTL index** (Mongo) | `expireAfterSeconds` on a date field | the server deletes in the background, a document at a time — the same per-row cost as `DELETE`, just not yours to schedule |

Partitioning has its own price: the partition key has to be part of every unique key (so `PRIMARY KEY (id)`
becomes `(id, published_at)` ✔), and the partitions for tomorrow must exist before tomorrow. A default
partition catches rows that have nowhere else to go — but then `CREATE TABLE … PARTITION OF` for that day
**fails** until you move those rows out by hand ✔. In PostgreSQL this is what `pg_partman` does;
in MySQL `REORGANIZE PARTITION` on a `MAXVALUE` partition. MySQL also forbids foreign keys on partitioned
tables ✔: `story_views → stories` becomes a convention, and the views are partitioned the same way.

## 2. Close friends: read the list when it is needed

The audience is checked on read against the list **now**: add a friend — they see the story; remove — they
don't. Copying the list into the story on creation ("a snapshot") breaks the `stories` test: the friend removed
afterwards still sees it.

The push is the same: "every close friend who can see it **at the moment it is published**". For a story
published now that is the list at creation; for a scheduled story — the list at 9:00, not at the time it was
written. The `scheduled` test removes a friend between the two moments and expects no push for them.

"Who can see it" includes lab 03: a close friend of a private account who does not follow it sees nothing and
gets nothing (the `friends` test); the same for a block either way.

## 3. A scheduled story: who does the work at 9:00

There are two things to do at `published_at`: show the story, and send the pushes.

**Showing** needs nothing at all: the filter `published_at <= now()` turns it on by itself, on time. A
`status = 'scheduled' → 'published'` column flipped by a job would be late by the job's period, and wrong if
the job is down.

**Pushing** needs a worker. The reference keeps a flag `push_due` on the story and an index on
`(published_at) WHERE push_due` (PG) — the worker asks "what is due" every 200 ms:

```sql
SELECT … FROM stories WHERE push_due AND published_at <= now()
  FOR UPDATE SKIP LOCKED LIMIT 50
```

then, in the same transaction, writes one row per friend into the push outbox of lab 06 and clears the flag.
Why this shape:

- **Not before.** The condition is in the query; a story scheduled for 9:00 cannot be picked up at 8:59. The
  `scheduled` test checks that no push arrived before the moment.
- **Two copies of the service.** `SKIP LOCKED` hands each due story to one of them ✔.
- **A crash in the middle.** The pushes and the flag are written in one transaction: either both or none, and
  the story is picked up again. The push key is derived from `(story, friend)`, so even a second run produces
  the same outbox rows — `ON CONFLICT DO NOTHING` — and the gateway the same keys.
- **Cancelled.** A deleted story has no row to pick up; a friend removed before 9:00 is not in the list read at
  9:00. Nothing needs to be "unscheduled".

Alternatives and what they cost:

| | |
|---|---|
| a delayed message in the broker (RabbitMQ delayed exchange, a Redpanda topic read with a delay) | the message is sent at creation; deleting the story or changing the list does not take it back — the consumer must re-check everything at 9:00 anyway |
| a Valkey sorted set `due` with score = time, `ZRANGEBYSCORE … LIMIT` | fast, but a second source of truth: write it in the same "transaction" as the story, or a crash between them loses or duplicates the work |
| `pg_cron` / MySQL `EVENT` | once a minute at best; still needs the same "what is due" query |

**Imported stories** (`published_at` in the past) send no push: the reference does not set `push_due` for them.

## 4. Views

`story_views (story_id, viewer_id, at)`, primary key `(story_id, viewer_id)`: a second view is a conflict that
changes nothing — `ON CONFLICT DO NOTHING` / `INSERT IGNORE` / `$setOnInsert`. An `UPDATE SET at = now()` on
conflict would move the viewer to the top of the list: the test views twice and expects the first time.

The author's own view is not recorded — it is not filtered on read but never written: `view_count` is a plain
count.

**`seen` and the tray.** The tray needs, for every active story of everyone you follow, whether you have seen
it. That is an anti-join against `story_views` by `(story_id, viewer_id)` — the primary key is the index.
Sorting the authors ("unseen first, then by the latest story") is done over a few dozen rows after the join;
nothing to index there.

**Stage 2** will make this expensive: a user who follows thousands of accounts, each with a few stories. The
query from lab 05 again: "the latest of the people I follow" — and the same two answers, on read or a
precomputed tray per follower.

## 5. Time in the database and in the service

Every check of "now" in the reference is the database's `now()`, not the service's clock — one clock for all
copies of the service. Two more traps with time:

- **MySQL `NOW()`** is in the session time zone; `TIMESTAMP` columns convert, `DATETIME` do not. The reference
  stores UTC in `DATETIME(6)` and compares with `UTC_TIMESTAMP(6)`. Mixing `NOW()` with UTC values shifts every
  story by the server's offset ✔.
- **PostgreSQL `now()`** is the start of the **transaction**, not of the statement ✔. In a long transaction
  "now" stands still. That is harmless for a request; a worker that loops inside one transaction would never
  see a story become due.

## Interview questions

1. Delete expired rows or filter them? What does deleting a million rows a day cost, and how do partitions
   change it?
2. How do you run a job "at 9:00 for this story" — reliably, once, not early, with two copies of the service?
3. A scheduled message in a broker vs a "due" query over a table: what happens when the story is deleted?
4. Why must a partition key be part of the primary key?
5. The TTL index in MongoDB: how exact is it?
6. Whose clock is "now" — the service's or the database's? Why does it matter?
