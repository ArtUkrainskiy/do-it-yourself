# 04 — Walkthrough: likes and comments

> ✔ marks a claim about a database that was checked live on PostgreSQL 17, MySQL 8.4 and MongoDB 8.0. In stage 2 every
> number comes from a measured run.

Read this **after** the lab is green. There is more than one right answer; here are the decisions and the
traps behind them.

## 1. A like is a row with a key

`likes(post_id, user_id, created_at)`, primary key `(post_id, user_id)`.

- The key **is** the idempotency: the database, not your code, makes sure there is one like per user and
  post. Any "check, then insert" in the application has a window between the two statements.
- The key order matters: `(post_id, user_id)` serves "who liked this post" and "did I like it". "What did I
  like" would need `(user_id, post_id)` — the contract does not ask for it, so do not pay for it.
- `liked_at` for the list needs `(post_id, created_at)`; hot posts need `(created_at, post_id)` (§7).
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

`lab.yaml` lists step 5 as `14-race-setup [race/*] 14-race-check`. The runner runs the setup, then
the files in brackets in parallel (`hurl --parallel`, 16 at a time), then the check. Twenty users like and comment on
one post, one user taps like ten times at once, another likes and unlikes from ten files at once. A race is a matter of
luck: a broken implementation may pass once. If you are unsure, run the step a few times.

---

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

# Stage 2: a viral post

Stage 1 asked for exact counters and got them by counting on every read. Stage 2 adds three years of likes, and one post
that everybody likes at once. At 10 requests a second the stage 1 design already times out on MySQL and kills the
service on MongoDB; PostgreSQL gives up at 20. Four changes fix most of it: stored counters (S1–S2), likes summed per
hour and day (S3), a limit on queries at once (S4), and lists that cut before they join (S5).

```bash
./poly db reset
./poly import social/04            # users, posts, follows, blocks, then likes and comments; resumable
./poly snapshot save               # social-04-s-1-<engine>
./poly load social/04 --label "what I changed"
./poly snapshot restore            # restart your service, re-apply your migrations
./poly load social/04 --label "after"
./poly report --compare <the run before>
```

The data: 1.8 million likes, 157,000 comments, and a top post with **9,982 likes, all given within one day**. Every
number below was measured on it; the full tables and how they were taken are in the
[appendix](#appendix-the-stage-2-numbers).

## S1. Count on read or store: the bill comes due

> **Lesson.** Counting on read costs as many rows as the post has likes, on every read. A stored counter makes the
> read cheap, and then every event that changes the count has to pay for it, in the same transaction.

The viral post took 25 ms in PostgreSQL for each of its reads, and every like returns the post with its counters. In
MongoDB the stage 1 reference counted in the application: it pulled every like of every post on the page into the
service, and at 10 requests a second the service ran out of its 512 MB and was killed. The database was fine.

Storing the counters, and keeping them exact:

- **Where.** In a narrow table of their own, `post_counts (post_id, likes, comments)`, not in `posts`. An update in
  PostgreSQL writes a new version of the row, and a post row is wide (text, media).
- **What changes them.** A like or an unlike that really inserted or deleted a row (the 201/200 of §2); a comment
  added or deleted; and a user deleted or restored — every post they liked or commented on (1,611 posts for the most
  active one). That last one needs an index on `likes (user_id)`: the stage 1 walkthrough said not to pay for "what did
  I like" — stored counters make you pay for it, or a deletion scans every like.
- **A like racing the liker's deletion.** The like locks the liker's user row `FOR SHARE`: either the deletion waits for
  the like and then moves its counter, or the like waits and sees the user deleted.
- **The backfill** runs once, under a lock, before the service takes traffic — or in batches while it does. For 1.8
  million likes it took 19 s in PostgreSQL, about 2 minutes in MongoDB, 8–10 minutes in MySQL.

## S2. The hot row

> **Lesson.** One counter row is one queue: likes of a viral post commit one at a time. Splitting the counter into N
> rows gives N queues; a read sums them.

16 connections like and unlike the viral post for 15 s, straight to the database:

| like + unlike pairs per second | PostgreSQL | MySQL | MongoDB |
|---|---|---|---|
| counter in 1 row | 661 | 466 | 16 |
| counter in 4 rows | 1,393 | 680 | 52 |
| counter in 16 rows | 1,912 | 741 | 115 |
| no counter (count on read) | 4,134 | 901 | 515 |

Compare within a column: the clients differ. In every row the like and its counters are **one transaction**.

- **PostgreSQL and MySQL wait**: the second update of a row waits for the first transaction to commit.
- **MongoDB aborts**: of two open transactions that write one document, one is aborted, and `with_transaction` runs it
  again from the start — 18 attempts per transaction on one document, 2 with 16 slots.
- **This is the price of the transaction, not of `$inc`.** Without a multi-document transaction an update of one
  document is atomic by itself, and the server retries it internally: the aborts disappear. The same test,
  counter in 1 document:

  | MongoDB | pairs per second |
  |---|---|
  | like and counters in one transaction | 17 |
  | like, then the counters, no transaction | 210 |
  | only the `$inc` of the counter | about 900 |

  What you give up is "both or neither": a crash between the like and the `$inc` leaves the counter wrong until
  someone recounts. If the product can live with that and a periodic recount, MongoDB takes a hot counter well. This
  contract asks for exact counts, so the reference pays for the transaction and uses slots.
- **Slots**: a like picks one of the N rows at random. The per-hour and per-day rows of S3 are exactly as hot and need
  slots too.
- **Off the request**: count in memory or in a cache and flush every second. This is how products survive real
  virality — and then the counter is a little behind, which this contract does not allow.

## S3. Hot: likes given in a window

> **Lesson.** Sum once per hour and per day, and read the sums. Count raw likes only for the minutes at the edges of
> the window, and the answer is still exact.

`/posts/hot?from&to` ranks posts by the likes given in `[from, to)`, over the posts the viewer may see. Over raw likes a
week in PostgreSQL was a scan of 315,000 likes, a hash join with all 420,000 posts and a sort on disk: 0.8 s. MySQL
took 8 s, MongoDB 7 s.

- **Rollups.** `likes_hourly` and `likes_daily` are kept together with the counters. A window is cut into whole days,
  whole hours at its ends, and the minutes before the first and after the last whole hour, counted over raw likes. The
  answers matched a count over raw likes on every random window tried. Rollups compress less than you would think:
  1.8 million likes became 1 million hourly rows and 444,000 daily ones.
- **Cut first, check visibility after.** Visibility depends on the viewer. Rank by count, keep the posts whose count can
  still make the top — at least the count at position 3 × limit, ties included — and check only those. If too few
  are left, check them all. Lab 03's suggestions work the same way.
- **Cover it.** In MongoDB an index `(at, post, n)` answers from the index alone: 0.81 → 0.27 s for a week. The price:
  `n` is in the index, so every like updates an index entry too.
- **No transaction for a read.** `$unionWith` is not allowed inside a MongoDB transaction; a service that wraps every
  request in one has to run this query outside it.

A month went from 1.65 s to 0.25 s in PostgreSQL, from more than 10 s to 0.3 s in MySQL, from 17 s to 0.55 s in
MongoDB. It is still the most expensive request: a week has 50,000 posts with likes, and an exact top has to add them
all up. At 40 requests a second it is what overloads MySQL.

## S4. Memory per query × queries at once

> **Lesson.** A buffer "per query" is multiplied by the number of queries running. Bound the number of queries in the
> service before you raise the buffer.

In MySQL, grouping 150,000 daily rows into 96,000 posts did not fit an in-memory temporary table of 16 MB
(`tmp_table_size`) and went to disk: 1.4 s for a month. With 32 MB it took 0.3 s. But dozens of such
queries at once, in a container of 1 GB, got mysqld killed for memory: with 64 MB, with 32 MB, and even with the default.

1. **A pool in the service** is what fixed it: at most 16 queries at once, the rest wait in the service, not in the
   database. A waiting request costs a little memory; a running query costs tens of megabytes. The next two were not
   enough without it.
2. **A cap for all sessions together**: `temptable_max_ram = 128M` (by default 1 GB here — the whole container). Beyond
   it temporary tables go to disk. The polygon's MySQL config now has it.
3. **The allocator**: glibc keeps freed memory in an arena per thread, so mysqld grew to the limit while its own
   accounting stayed flat. `MALLOC_ARENA_MAX=2` (also in the polygon now) slowed that down.

## S5. Lists of a viral post

> **Lesson.** Take one page from the index first, join after.

"Who liked it" is lab 03's follower list again: newest first, ties by username. PostgreSQL walks
`(post_id, created_at)` and sorts only within equal times: 5 ms. MySQL and MongoDB joined all 9,982 likers to sort them:
77 ms and 0.94 s. Cutting the page on `likes` first and joining after took them to 16 and 19 ms, with the same
pages as one full sort.

## S6. Left for you

- A cache for "hot": a window that ended in the past changes only when someone unlikes an old like or a user is
  deleted or restored. What would you invalidate, and when?
- A top-K over days without adding up every post: keep each day's posts by count and stop when the K-th total
  cannot be beaten by the rest (Fagin's threshold algorithm).
- Counters off the request: increments in a cache, flushed every second. What does the contract have to allow?
- Scale m: ten times the users and the likes; the viral post grows too, but less. Which numbers above grow with what?

## Stage 2 interview questions

1. A post gets 5,000 likes a second. Your counter is a column. What happens in PostgreSQL, in MySQL, in MongoDB, and
   what do you change?
2. Counter shards: how many, how do you pick one, what does a read cost, and how do you keep them exact?
3. You store `like_count`. A user who liked 10,000 posts deletes their account. What does that cost, and how do you
   make it not block?
4. "The posts with the most likes given in an arbitrary window": design it so it is exact and does not scan every
   like.
5. Why can a per-session buffer that made a query 4× faster kill the database under load?
6. A bulk import of comments where a reply may come before the comment it answers: what do you do with the foreign key?

---

## Appendix: the stage 2 numbers

**The data.** 1,799,800 likes and 157,083 comments (25,696 of them replies, 4,711 deleted). Two thirds of the posts have a
like; of those the median has 3, the 99th percentile 58. The last day has 91,246 likes, the last week 315,000. One user
liked 1,611 posts.

**How the numbers below were taken.** As in labs 02–03: 2 CPU, 3.8 GB; the DB capped at 2 CPU / 1 GB; steps of 10, 20
and 40 requests per second for 30 s after a warm-up. The mix of `load/stage2.js`: a hot post opened 14%, author feeds
12%, hashtag feeds 6% (every post with its counters), a like of a hot post 14%, a like of one of the 3 viral posts
10%, unlike 5%, who liked 6%, comments 10%, replies 5%, a new comment or reply 6%, "hot" over the last day, week or
month 12%. *Before*: lab 03 after its stage 2 plus the lab 04 stage 1 version of the author's reference
implementations, with counters counted on read. They are not in the repository, to avoid spoilers.
*After*: their stage 2 version.

| p99 (errors) | 10 rps | 20 rps | 40 rps |
|---|---|---|---|
| PostgreSQL before | 1.9 s | 9.7 s (56 dropped) | 10 s, the timeout (639 dropped) |
| PostgreSQL after | 180 ms | 245 ms | 301 ms |
| MySQL before | 10 s (11% errors) | 10 s (13%) | 10 s (10%) |
| MySQL after | 269 ms | 312 ms | overloaded: 429 dropped, "hot" up to 10 s |
| MongoDB before | the service died (89% errors) | — | — |
| MongoDB after | 566 ms | 627 ms | 2.8 s, no errors |

| one request (warm) | PostgreSQL | MySQL | MongoDB |
|---|---|---|---|
| the viral post (9,982 likes) | 25 → 3.5 ms | 63 → 14 ms | 123 → 19 ms |
| who liked it, first page | 4 → 5 ms | 77 → 16 ms | 941 → 19 ms |
| hot, last day | 377 → 95 ms | 2.7 s → 97 ms | 2.2 s → 132 ms |
| hot, last week | 821 → 145 ms | 7.9 s → 156 ms | 6.8 s → 273 ms |
| hot, last 30 days | 1.65 s → 247 ms | over 10 s → 301 ms | 17 s → 548 ms |

**The hot row (S2).** 16 connections for 15 s, each transaction a like or an unlike by a random user: pgbench for
PostgreSQL, a Python client limited to 1 CPU for MySQL and MongoDB. Every counter matched a recount afterwards. MongoDB
attempts per transaction: 18 with 1 document, 4.9 with 4, 1.9 with 16, 1.0 without a counter. The runs without a transaction
were made separately, on one post with 9,982 likes.

**The backfill (S1).** PostgreSQL 19 s, MongoDB 125 s, MySQL 455 and 584 s (two runs).

**Exactness (S3).** Random windows and viewers compared with a count over raw likes: 40 in PostgreSQL, 16 in MySQL, 20 in
MongoDB, no difference.

**A trap of measuring.** A verification script run with `mongosh` inside the database container got mongod killed: its
memory counts against the container's limit. Run your tools outside.
