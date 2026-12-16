# Hints: from "where to look" to "what to do"

## Who is the first in the queue

Run this in `./poly app shell` about 12 s after the start of `./poly reproduce`:

```sql
SELECT pid, application_name, state, wait_event_type, wait_event, pg_blocking_pids(pid) AS waits_for, left(query, 60)
FROM pg_stat_activity WHERE datname = current_database() ORDER BY xact_start;
```

Most of them wait for one session. What does that one wait for? And the one it waits for: is it doing anything at all?

## Why readers wait for a reader

`SELECT` takes the weakest lock on a table, `ACCESS SHARE`, and keeps it until the **transaction** ends. `ALTER TABLE` needs the strongest one, `ACCESS EXCLUSIVE`,
which is compatible with nothing. So it waits for the report.

A lock has a queue. Whoever comes later and conflicts with somebody who is *waiting* stands behind them. Every new `SELECT` conflicts with the waiting
`ALTER`. The 2 ms are the time of the work, not of the wait.

You cannot make the report shorter. But who says that the `ALTER` has to stand in the queue for so long?

## Give up, and come back

`SET lock_timeout = '500ms'`: whoever does not get a lock in this time gets an error, and the queue behind them goes on. Then try again a second later, until
it works. The shorter the timeout, the less people feel it.

Now the first `ALTER` gets through. But look how long everything after it takes, and what it holds: `migrate()` runs all of it in **one
transaction**, and a lock is kept until its end.

## One transaction for each step

- The column: alone, 2 ms. Without `NOT NULL`: 2.3 does not know it. What should be in it for a post that 2.3 writes?
- The old posts: in batches of some thousand, each with its own commit. An `UPDATE` of all rows locks every row until the end, and people like and comment on them.
- The index: `CREATE INDEX CONCURRENTLY` does not block writers. It does not run inside a transaction: `migrate()` has to know that.

If a migration stops halfway, it starts again from there: can each of your files run twice?

## Two versions on one schema

A comment through 2.3 changes `comment_count`, and nothing else. Your new column must change too, and the code of 2.3 cannot do it. Who sees every comment, whichever version writes it?
The database: a trigger. It has to be there **before** you fill the old posts, or the comments in between are lost.

And your batches: what if somebody comments on a post at the moment you fill it? Write only where the column is still empty, and let the trigger never move the time back.
