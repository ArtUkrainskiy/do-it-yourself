# 04 — Walkthrough: likes and comments

> Status: the tests pass on reference implementations for PostgreSQL 17, MySQL 8.4 and MongoDB 8.0 (and the
> lab 01–03 tests stay green on them), and catch the typical mistakes (checked by breaking the references on
> purpose: 24 mistakes, all caught; `to` being exclusive is not checked — it shows only below a millisecond). The DB-specific claims marked ✔ were checked live (2026-12-10). Waiting for the author's review.

Read this **after** the lab is green. There is more than one right answer; here are the decisions and the
traps behind them.

## 1. A like is a row with a key

`likes(post_id, user_id, created_at)`, primary key `(post_id, user_id)`.

- The key **is** the idempotency: the database, not your code, makes sure there is one like per user and
  post. Any "check, then insert" in the application has a window between the two statements.
- The key order matters: `(post_id, user_id)` serves "who liked this post" and "did I like it". "What did I
  like" would need `(user_id, post_id)` — the contract does not ask for it, so do not pay for it.
- `liked_at` for the list needs `(post_id, created_at)`; hot posts need `(created_at, post_id)` (§6).
- **Mongo**: a `likes` collection with a unique index on `{post, user}`, not an array of user ids inside the
  post. A viral post's array grows without bound, and every like rewrites the document — the same reason
  followers were not an array in lab 03.

## 2. 201 or 200 in one statement

"Liked now" or "already liked" must come from the statement that writes, not from a `SELECT` before it.

- **PostgreSQL**: `INSERT … ON CONFLICT DO NOTHING RETURNING 1` — a row back means inserted. Two concurrent
  inserts of the same pair: the second waits for the first to commit and then does nothing ✔.
- **MySQL**: `INSERT … ON DUPLICATE KEY UPDATE post_id = post_id` — affected rows 1 means inserted, 0 means
  it was there (a no-op update). Your driver must not set `CLIENT_FOUND_ROWS`, or a duplicate returns 1 (lab
  03, §3). `INSERT IGNORE` also works but turns **every** error into a warning: a like on a post that does
  not exist would silently insert nothing ✔ — you lose the foreign key as a safety net.
- **Mongo**: `updateOne({post, user}, {$setOnInsert: {created_at}}, {upsert: true})` — `upsertedId` is set only
  when a document was inserted. Inside a transaction two such upserts conflict; the driver's
  `withTransaction` retries the loser, which then finds the like.

The race step catches the "check, then insert" version: on PostgreSQL a reference that does
`SELECT` and then `INSERT` fails the double-tap test — the second insert hits the primary key, and the user
gets a 500. On Mongo the same code **inside a transaction** passes: the second insert of the key is a write
conflict, `withTransaction` retries the whole transaction, and the retried `find` sees the like. Outside a
transaction it is a duplicate key error (E11000). It works, but by accident of the retry loop — the
upsert says what you mean.

## 3. Counters: count or store

Every post in every response needs `like_count` and `comment_count`. Two ways:

**Count on read** (the references do this). `SELECT count(*) FROM likes JOIN users … WHERE post_id = $1`
with the index from §1 is exact by construction: nothing to keep in sync, deleted users drop out by the join.
The cost is proportional to the number of likes: fine for a page of ordinary posts, too slow for a post with
a million likes — that is stage 2.

**Store on the post** — `posts.like_count`. Then three things must hold:

- The increment is atomic: `UPDATE posts SET like_count = like_count + 1`, never "read, add one, write back".
  A reference that reads the counter, adds one and writes it back ends the race step with 4 likes out of 20.
- It changes only when a like was really inserted or deleted (the 201/200 from §2), in the same transaction.
- A deleted user's likes stop counting, and count again on restore. With stored counters that means
  touching every post the user ever liked or commented on, on delete **and** on restore. This is the
  usual reason teams that store counters let them drift and recount in the background; the contract here
  wants them exact.

The atomic increment has its own cost: every like of a viral post locks the same row, so likes on it go
one at a time. Splitting the counter into N rows (`post_id, shard, n`) and summing them on read is the
classic fix — at stage 2, where it matters.

## 4. Which snapshot does the response read

A response to a write shows the new counters. That means a read after your write — in which snapshot?

- **PostgreSQL, READ COMMITTED** (the default): every statement takes a new snapshot, so the `SELECT` after
  the `INSERT` sees everything committed before it. Fine.
- **MySQL, REPEATABLE READ** (the default): the snapshot is taken at the first read of the transaction and
  kept. Two taps of the same user: both read the post (snapshot taken), the first inserts the like and
  commits, the second's `INSERT … ON DUPLICATE KEY` waits, finds the duplicate and does nothing — and its
  `SELECT` of the counters reads the **old** snapshot, with no like at all: `liked_by_me: false` to the user
  who has just liked the post ✔. The race step catches it. Fixes: read the response after `COMMIT`, or use
  READ COMMITTED for these requests.
- **PostgreSQL, REPEATABLE READ** does not hide the problem — it refuses: `ON CONFLICT DO NOTHING` against a
  row the snapshot cannot see raises a serialization failure ✔, and you must retry the transaction.
- **Mongo**: a transaction reads one snapshot too. The concurrent upsert gets a write conflict, and the retry
  starts with a fresh snapshot, so the response is right.

## 5. Comments: threads one level deep

`comments(id, post_id, thread_id, reply_to_id, author_id, text, created_at, deleted_at)`.

- `thread_id` is the top-level comment (`NULL` for a top-level one). A reply to a reply gets the **same**
  `thread_id`: the tree is flattened to two levels on write. Then "top-level comments" is
  `WHERE post_id = $1 AND thread_id IS NULL ORDER BY created_at, id` and "the replies of a thread" is
  `WHERE thread_id = $1 ORDER BY created_at, id` — two index range scans, no recursion.
- `reply_to_id` keeps who answered whom, for the `@name` in front of a reply. `reply_to` in the response is
  the **current** name of that comment's author — a join, not a copy.
- A tree of any depth (Reddit, Hacker News) is a different problem: an adjacency list with a recursive CTE,
  a materialized path (`'0001.0007.0003'`, sorted as text), or a closure table. Each trades write cost for
  read cost; this is a common interview question.
- Cursors are `(created_at, id)` in ascending order, as in lab 01 but the other way round.

## 6. Gone comments and placeholders

A comment is gone if it is deleted or its author is deleted. Soft delete (`deleted_at`) is not optional
here: a deleted top-level comment with replies must stay as a placeholder, and a deleted user's comments
must come back on restore.

- The placeholder rule — listed while `reply_count > 0` — is computed on read. The tests delete the last
  reply of a placeholder and expect the placeholder to vanish; storing a "has replies" flag would need to be
  updated on every delete and on every user delete and restore.
- `reply_count` and `comment_count` ignore blocks, like every counter since lab 03; the lists do not. A reply
  by someone who blocked the viewer is gone for that viewer.
- A placeholder cannot be answered: `reply_to_id` must point to a comment that is not gone.

## 7. Hot posts

"Likes given in `[from, to)`" is a range over `likes.created_at`, grouped by post: the index
`(created_at, post_id)` makes it a range scan plus a hash aggregate. Note what it is **not**: the posts with
the most likes in total (a post with a thousand old likes is not hot today), and not "posts created in the
period".

Visibility is applied after the aggregate: count per post, then join posts and keep the visible ones, then
sort and cut. Cutting first and filtering after returns fewer than `limit` posts for a viewer who may not
see some of the top ones.

At scale nobody aggregates raw likes on every request: an hourly table `(hour, post_id, likes)` updated as
likes arrive (or by a stream), and "hot" sums a few rows. That is stage 2.

## 8. How the race step works

`lab.yaml` lists step 5 as `14-race-setup [race/*] 14-race-check`. The runner runs the setup, then **all**
the files in brackets at the same time (`hurl --parallel`), then the check. Twenty users like and comment on
one post, one user taps like ten times at once, another likes and unlikes in a loop. A race is a matter of
luck: a broken implementation may pass once. If you are unsure, run the step a few times.

## Interview questions

1. Two requests like the same post by the same user at the same time. Walk through what your database does
   with each statement.
2. `INSERT IGNORE` versus `ON DUPLICATE KEY UPDATE` versus `ON CONFLICT DO NOTHING`: what does each hide?
3. Counters: count on read or store? What breaks a stored counter, and how do you repair one that drifted?
4. A post gets 5,000 likes a second. What is the bottleneck in your design, and what do you change?
5. In REPEATABLE READ, can a request fail to see a row that another transaction committed before this
   request's own write finished? Show it.
6. Comments of unlimited depth: adjacency list, materialized path, closure table, nested sets. Which would
   you pick for Reddit, and why?
7. A user with 200,000 likes is deleted. What does your implementation do on delete and on restore?
8. "Trending in the last hour" for 100 million likes a day: how do you compute it?
