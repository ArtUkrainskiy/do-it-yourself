# Hints: from "where to look" to "what to do"

## Look at the connections

Run `./poly reproduce`. When it is frozen, in another terminal: `./poly app shell`, then

```sql
SELECT pid, state, wait_event_type, now() - xact_start AS in_transaction, left(query, 70) AS last_query
FROM pg_stat_activity WHERE application_name = 'kadr';
```

How many are there? How many does `kadr/config.py` allow? `state` is the interesting column.

## Who holds the connections

All ten are `idle in transaction`: a transaction is open, and the database is waiting for **the service** to send the next
statement. The last statement is `INSERT INTO notifications …`. What does the code do after it, before the commit?

## Why a profile waits

`notifications.create()` runs inside the transaction of the like, and it calls the gateway. So for the time of the call a like
holds one connection of the pool (and the lock of the post's row). About 4 likes and comments a second × 6 seconds = 24 connections, there are
10. Opening a profile needs one too.

A bigger pool only moves the number. And even with a thousand connections the person who taps "like" waits 6 seconds.

## Out of the request — but where to?

The call has to leave the transaction *and* the request. If you keep "to be sent" in memory (a thread, a queue in
the process), a restart loses it; look at the end of the ticket. If you send before the commit, you may push a like that is
rolled back. What do you have that is committed together with the like, at no extra cost?

## The outbox

A table: one row per push to send, inserted **in the transaction of the like**. A worker (a thread of the service is
enough here) takes a row, calls the gateway, deletes or marks the row. Then look closer:

- the worker must not hold a transaction while it waits for the gateway, or you have moved the problem;
- two workers must not take the same row at the same time (`FOR UPDATE SKIP LOCKED`), and a row taken by a worker that has died must
  come back;
- an error: try again later, with a growing pause, and not for ever faster;
- the same `Idempotency-Key` on every attempt of the same push;
- what about the 50,000 notifications that are already in the table?
