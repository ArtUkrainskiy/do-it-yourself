# 06 — Walkthrough: notifications

> Status: the tests pass on reference implementations for PostgreSQL 17, MySQL 8.4 and MongoDB 8.0 (and the
> lab 01–05 tests stay green on them), and catch the typical mistakes (checked by breaking the references on
> purpose: 12 mistakes, all caught). The claims marked ✔ were checked live (2026-12-11). Waiting for the author's
> review.

Read this **after** the lab is green. There is more than one right answer; here are the decisions and the
traps behind them.

## 1. A group and its events

Two tables:

- `notif_groups(id, recipient_id, type, post_id, comment_id, read_at)` — what the user sees as one line;
- `notif_events(group_id, source, actor_id, at)` — what put each actor there. `source` names the thing that
  caused the event: `l:<post>:<user>` for a like, `c:<comment>` for a comment, `f:<follower>:<target>` for a
  follow.

Why not a counter on the group (`actor_count = actor_count + 1`)? Because the contract takes events back: an
unlike, a deleted comment, an approved request remove the event, and an actor who is deleted, or who blocks the
recipient, must drop out of `actors` and `actor_count` and come back later. A counter cannot tell who to
subtract; a set of events can. `actors`, `actor_count` and `updated_at` are computed on read over the events
whose actors are shown — the same idea as the counters of lab 04.

- **Undo by source, not by actor.** An actor can be in a group twice: a comment and a reply. Deleting one
  comment must not remove the actor; deleting by `source` removes exactly that event.
- `updated_at` is the latest event that is **still there**. Store it on the group and an unlike leaves the group
  on top with a time nobody can explain.

## 2. One unread group per kind — under concurrency

"Join the unread group, or start one" is a check and an insert. Twenty likes at the same moment, done naively:
twenty groups and twenty pushes. The fix is a unique constraint that exists **only while the group is unread**:

- **PostgreSQL**: a partial unique index
  `ON notif_groups (recipient_id, type, coalesce(post_id, …)) WHERE read_at IS NULL AND type <> 'reply'`, and
  `INSERT … ON CONFLICT (…) WHERE … DO NOTHING RETURNING id` — a row back means "a new group: send a push". The
  `coalesce` is needed because `NULL`s are never equal: without it, follow groups (no post) would not conflict.
- **MySQL** has no partial indexes. The reference keeps a column `open_key` that is set while the group is unread
  and `NULL` once read; `UNIQUE (open_key)` allows any number of `NULL`s. `INSERT … ON DUPLICATE KEY UPDATE id = id`:
  1 affected row — new, 0 — exists. Then read the existing group's id **with `FOR UPDATE`**: a plain `SELECT` reads
  the transaction's snapshot (REPEATABLE READ) and does not see a group that another transaction created a moment
  ago. Without it the race step fails: the event goes to a group that does not exist (a foreign key error) ✔.
- **Mongo**: a partial unique index on `open_key` (`partialFilterExpression: {open_key: {$exists: true}}`), and on
  read `$unset` it. Use an upsert (`updateOne({open_key}, {$setOnInsert: …}, {upsert: true})`, `upsertedId` = new),
  not an insert that you catch: inside a transaction a duplicate key error aborts the whole transaction — the next
  operation gets `NoSuchTransaction` ✔.

## 3. Where the events come from

Every write path of labs 03–04 can make or undo a notification: like, unlike, comment, delete comment, follow,
unfollow, remove a follower, approve, decline, block (it cuts follows), going public (it approves every request).
Miss one and its notification never leaves.

- PostgreSQL and MySQL references use **triggers** on `likes`, `comments`, `follows`: no code path can forget,
  and the event is in the same transaction as the change. The cost: logic in the database, harder to test and to
  read; MySQL needs one trigger per operation and does not fire triggers for foreign key cascades.
- The Mongo reference wraps each write function and writes the notification in the same transaction. Change
  streams are the asynchronous alternative: a consumer reads the changes and builds notifications — the lag is
  allowed (5 s), and the write path does not get slower.

## 4. Read up to a moment

"Mark all as read" has a race: the app shows the list, a like arrives, the user taps — and the new like is marked
read without ever being seen. `up_to` is the `updated_at` of the newest group the app has shown; groups with a
later event stay unread.

The comparison is to the millisecond, as in lab 05. MySQL adds a trap: `CAST(t AS DATETIME(3))` **rounds** —
`10:00:00.999999` becomes `10:00:01.000` ✔ — unless the `TIME_TRUNCATE_FRACTIONAL` SQL mode is on (it is off by
default ✔). The reference cuts the microseconds off: `t - INTERVAL MICROSECOND(t) % 1000 MICROSECOND`.

## 5. Push: the outbox and the gateway

Sending the push inside the like request breaks both ways: a slow gateway makes the like slow (the test measures
it), and a crash after the commit loses the push. The reference writes the push into `push_outbox` in the same
transaction as the event (§3), and a worker sends it:

1. **Lease** a batch: `UPDATE … SET next_at = now() + 10 s WHERE key IN (SELECT … FOR UPDATE SKIP LOCKED)`. The
   rows are invisible to other workers for 10 s; if this worker dies, they come back by themselves.
2. Send them **in parallel** — one slow push must not hold the others.
3. `202` → delete the row. Anything else, or a timeout → `next_at = now() + backoff` (0.2 s, 0.4 s, … at most 2 s:
   short enough to catch a gateway that comes back within the 10 s the contract gives).

### Exactly once = at least once + an idempotency key

The worker cannot know whether a push that timed out was delivered. So it retries, and **the same key** makes the
retry harmless: the gateway delivers a key once. In step 5 the gateway delivers the push and still answers 500;
a worker that makes a new key per attempt delivers it three times. The key is generated **once**, when the push is
created (here: the group's id), and stored with it — not at send time.

The same pattern is everywhere an external system is called: payments, emails, webhooks. A gateway without
idempotency keys gives you at-least-once at best; say so, and design the push text so a duplicate does no harm.

## 6. The badge

`unread-count` runs on every app open — the most frequent query of the lab. The reference computes it with the
same query as the list. At stage 2 that is too expensive: a counter per user (in the DB or in the cache) that
events increment and reads reset — and the same trouble as §1: undo, deleted actors, blocks. Real products accept
an approximate badge and an exact list.

## Interview questions

1. Design "X and 5 others liked your post". What is stored, and what happens on an unlike?
2. Two likes arrive at the same moment. How do you make sure there is one group and one push?
3. Partial unique indexes: what they are, and how to emulate one in MySQL.
4. The transactional outbox: why, how a worker picks rows (`SKIP LOCKED`), what happens when it crashes.
5. "Exactly once" delivery to an external API: is it possible? What do idempotency keys give, and where is the key
   generated?
6. Retries: backoff, jitter, a deadline. What do you do with a push that has failed for an hour?
7. Triggers vs application code vs change data capture for derived data: trade-offs.
8. The unread badge for 100 million users: where do you keep it, and how wrong may it be?
