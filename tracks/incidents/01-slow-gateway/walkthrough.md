# 01 — The app froze: walkthrough

> ✔ — checked live on the service you were given. The numbers are from a laptop with 2 CPUs: compare their order, not the
> milliseconds.

## The cause in one paragraph

`posts.like()` opens a transaction, writes the like, the counter and the notification, and `notifications.create()` calls
`push.send()` — an HTTP request to someone else's server, inside our transaction. While the gateway thinks, the like holds a
connection of the pool. The pool has 10. With 4 likes and comments a second and 6 seconds per push, 24 would be needed; the 11th request of any
kind, a profile too, waits for a connection. Nothing is *working*: that is why the CPU is idle everywhere.

## 1. Finding it

✔ `./poly reproduce` with the original service, the gateway takes 6 s:

| | normal | gateway slow |
|---|---|---|
| open a profile | 2 ms | median 4,577 ms, max 10,002 ms |
| open a post | 2 ms | median 4,797 ms |
| like | 6 ms | median 9,942 ms, 20 of 41 failed |

And 107 requests were never sent: all 50 people were already waiting.

The evidence is in `pg_stat_activity`, if you look **while** it happens:

```
        state        | wait_event_type | wait_event |         last query             | count |   longest
 idle in transaction | Client          | ClientRead | INSERT INTO notifications (…)  |    10 | 00:00:08.2
```

`idle in transaction` + `ClientRead`: the database is waiting for the application. Ten of ten. Nothing is slow in the slow
query log, because no query is slow. The log of the service has the other half, a little later: `PoolTimeout: couldn't get a connection
after 10.00 sec`, on requests that have done nothing wrong.

**The formula** (Little's law): connections in use = requests per second × seconds each holds one. A like
holds it for 6 ms: 4 × 0.006 = 0.024 connections. With the push inside: 4 × 6 = 24. The load has not changed; the time has, a thousand times.

Two more effects of the same line:

- The like also holds **the lock of the post's row** (`UPDATE posts SET like_count …`) until the push is done. Likes of one popular post go one by
  one, 6 seconds each, whatever the pool is.
- `/health` runs `SELECT 1` through the same pool: ✔ it answered in 4 s. An orchestrator with a 1 s probe kills the process —
  and a restart loses what is in flight, then the pool fills again. "Is the process alive" (liveness) should not ask the database; "can I take
  traffic" (readiness) may.

## 2. Repairs that are not enough

| Repair | What it helps ✔ | What stays broken ✔ |
|---|---|---|
| A pool of 90 | profiles open in 2 ms again | a like still takes 6 s, 5 of 65 failed; likes of the same post wait for each other; PostgreSQL here allows 100 connections in all, so one more copy of the service, or a gateway twice as slow, and you are back |
| A timeout of 0.5 s, one attempt | the freeze is shorter | a like takes 0.7 s (up to 1.3 s when two wait for the same post), and every push that did not make it is lost |
| The push after the commit, in the request | profiles are fine, connections are free | the person waits 6 s for a like; a gateway that is down → the push is lost; a process killed between the commit and the push → lost |
| A background thread per push, retrying | every answer is fast, short outages are survived | the pushes waiting in memory die with the process: a deploy is enough. And nothing limits the number of threads |

The background thread is the dangerous one: in a demo everything works. It fails on the day of a deploy during an outage, and nobody will
connect the two.

Still, the timeout matters, and the original one (30 s × 3 attempts) is far too long. Every call to another system needs
one, and a limit on how many calls run at once (a bulkhead), so that one dependency cannot take everything.

## 3. The repair: an outbox

```sql
CREATE TABLE push_outbox (
    notification_id bigint PRIMARY KEY REFERENCES notifications,
    user_id uuid NOT NULL, kind text NOT NULL, text text NOT NULL,
    attempts int NOT NULL DEFAULT 0,
    next_attempt_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX push_outbox_due ON push_outbox (next_attempt_at);
```

The like inserts a row **in its own transaction**. Both are committed or neither: there is no moment when the like exists and the
push is only in memory, and no push for a like that was rolled back.

Workers (four threads of the service in the reference) do the rest. Taking a push:

```sql
UPDATE push_outbox SET attempts = attempts + 1, next_attempt_at = now() + interval '20 seconds'
WHERE notification_id = (SELECT notification_id FROM push_outbox WHERE next_attempt_at <= now()
                         ORDER BY next_attempt_at LIMIT 1 FOR UPDATE SKIP LOCKED)
RETURNING *;
```

The transaction ends **here**. Then the HTTP call, with nothing held. Then `DELETE` on success, or `next_attempt_at = now() + pause`
on an error, the pause growing (2, 4, 8, 15 s).

- **`SKIP LOCKED`**: two workers never wait for each other and never take the same row.
- **The 20 seconds are a lease.** If the worker dies, the row comes back by itself. The lease must be longer than the timeout of
  the call (10 s), or a slow push is taken by a second worker.
- The tempting version — `SELECT … FOR UPDATE SKIP LOCKED`, the HTTP call, `DELETE`, all in one transaction — is shorter, and a crash releases the row at
  once. It holds one connection per worker for the time of the call. With 4 workers and a pool of 10 that is a bounded
  price; with workers = pool size it is this incident again. Long transactions also keep `VACUUM` from cleaning up.

✔ The same load after the repair: a like 4 ms (max 9 ms) while the gateway takes 6 s; profiles 2 ms.

## 4. Once

The worker sends the push, the gateway delivers it, the process is killed before the answer. After the restart the row is still there.
Send it again? The service cannot know. If it does not, a push that did fail is lost; if it does, this one comes twice. "Exactly once"
over a network does not exist; what exists is **at least once + a receiver that recognises repeats**: the `Idempotency-Key`.

The key must be the same on every attempt, so it comes from the data (`notification-123`), not from the attempt. The original code had this right; a
repair that makes a `uuid4()` per attempt breaks it, and only step 4 notices.

If the other side has no idempotency keys, you choose: lose some or repeat some. For pushes, probably repeat. For payments, ask them first
("what happened to my operation X?").

## 5. Old notifications

A shorter design: no new table, a column `notifications.pushed_at`, and the worker looks for `pushed_at IS NULL`. It works — and at the first start
it finds 50,000 notifications without a date and sends 50,000 pushes about likes from last winter. The migration has to say that the past is done:

```sql
ALTER TABLE notifications ADD COLUMN pushed_at timestamptz;
UPDATE notifications SET pushed_at = created_at;            -- on a big live table: in batches
CREATE INDEX ON notifications (id) WHERE pushed_at IS NULL; -- small: only what is waiting
```

Before every release with a new background worker, ask: what will it find on its first run?

## 6. Left for you

- The provider is down for an hour: a like from 14:05 is pushed at 15:00, together with 10,000 others. Do people want that? A push may have
  a time after which it is not worth sending.
- After an outage all pushes are due at once. What does the provider say to your 10,000 requests? (Jitter in the pauses, a limit per second.)
- A push the gateway rejects with 400 will never succeed. The reference tries for ever. Where should it go, and who looks there?
- How would you have seen it at 14:06? The age of the oldest row in the outbox, the number of free connections in the pool and the time spent waiting for one
  are worth a graph and an alert.
- `SELECT` every 0.3 s by each worker is cheap here. `LISTEN/NOTIFY` wakes them at once; keep the polling anyway, a notification can be missed.

## Interview questions

1. The service does not answer, the CPU of the service and of the database is near zero. What do you look at, in which order?
2. What does `idle in transaction` mean, and whose fault is it? What does `idle_in_transaction_session_timeout` do, and would it have
   helped here?
3. 200 requests a second, 20 ms each in a transaction. How many connections do you need? And if one external call of 300 ms gets into it?
4. Why not just set the pool to 500?
5. Where is the push between the commit and the gateway, in each of: send before the commit, send after it, a thread, Redis, a broker, an outbox? What is
   lost if the process dies?
6. You publish to Kafka instead of a table, right after the commit. What is different from the thread? What is still missing?
7. Why is "exactly once" impossible to promise alone, and what do you need from the other side?
8. Two copies of the service run the same workers. What changes? What if the lease is shorter than the timeout?
9. What else can keep a connection for a long time: name three things besides a call to another service.
