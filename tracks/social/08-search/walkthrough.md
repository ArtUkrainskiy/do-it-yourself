# 08 — Walkthrough: search, trends, analytics

> Status: the tests pass on reference implementations for PostgreSQL 17, MySQL 8.4 and MongoDB 8.0 (and the
> lab 01–07 tests stay green on them), and catch the typical mistakes (checked by breaking the references on
> purpose: 16 mistakes, 14 caught; the other two are invisible from outside — see "What the tests cannot see").
> The claims marked ✔ were checked live (2026-12-11). Waiting for the author's review.

Read this **after** the lab is green. There is more than one right answer; here are the decisions and the
traps behind them.

## 1. People search

**The username prefix.** `lower(username) LIKE 'q%'` can use a B-tree index — but only one built for it:

- PostgreSQL: an index on `lower(username) text_pattern_ops` (or a database with `C` collation) turns
  `LIKE 'anna%'` into a range scan `>= 'anna' AND < 'annb'` ✔. `starts_with(lower(username), 'anna')` gets the
  same range scan (PostgreSQL 17) ✔ — and has no wildcards to escape. With a default-collation index and no
  `text_pattern_ops`, neither can use it.
- MySQL: `LIKE 'anna%'` on an indexed column is a range scan; on `lower(username)` it needs a functional index
  (or a case-insensitive collation, which MySQL has by default).
- MongoDB: an anchored regex `^anna` on a lower-cased field uses its index; a case-insensitive regex (`/i`)
  does not use it efficiently — that is why the earlier labs keep `username_lc`.

And `LIKE` has wildcards: `q = "an_a"` must not find "anna". Escape `%`, `_` and `\`, or compare
`LEFT(x, len(q)) = q` (the MySQL reference), or use `starts_with` (PG). The test sends `%` and `\_`.

**A word of the display name.** No B-tree helps with "any word starts with". Options:

| | |
|---|---|
| a table of words `(word, user_id)` with a B-tree on `word` | the classic answer: prefix scan, then join. Rewrite the words on every rename |
| PostgreSQL `pg_trgm` GIN index | supports `LIKE '%q%'` and regex `(^| )q` directly; with a short `q` (1–2 characters) it has no trigrams to use |
| MongoDB: an array of words with a multikey index | an anchored regex over the array elements |
| the search cluster | where it ends up in production — the next sections are exactly that, for posts |

The references scan the candidates (fine for stage 1). Stage 2 will have a million users.

**Ranking.** The order is a sort key: `(exact match, followed by me, followers_count, username)`.
`followers_count` counts `following` only — a pending request to a private account is not a follower (the test
checks the order while three requests are pending). Counting it per candidate is a correlated count: cheap for
ten candidates, not for ten thousand users whose names start with "a" — which is why real systems store the
counter (lab 04) or rank in the search engine.

## 2. Trends over a sliding window

"Distinct authors who used the tag in the last 24 hours" — computed on read it is one query: the network's posts
of the last 48 hours, unnest the tags, `count(DISTINCT author) FILTER (WHERE created_at > now() - 24h)`. Two
traps:

- **Authors, not posts.** One person posting `#sale` ten times is not a trend. The test has an author who uses
  a tag twice.
- **The window slides.** Hourly buckets (`date_trunc('hour', …)`) are the usual precomputation — and they make
  the window up to an hour wider. The test watches a post leave the window on the second; a bucketed answer is
  wrong for most of the hour.

Precomputing: per (tag, hour) a set of authors (a HyperLogLog in Valkey — `PFADD` / `PFCOUNT` over 24 keys —
for an approximate count of distinct authors, or an exact set in the database). Then "the last 24 hours" is 24
buckets plus the edges: the partial hour at each end is read from the posts. And these trends are **per
network**: a global trend is one counter per tag, a network trend is a different answer for every user — the
same fan-out on read / on write question as the feed of lab 05.

## 3. Percentiles

The contract defines "nearest rank": sort, take the value at position ⌈p × n⌉. What the databases give you:

- **PostgreSQL**: `percentile_disc(0.5) WITHIN GROUP (ORDER BY x)` is exactly nearest rank ✔.
  `percentile_cont` interpolates: on `[0, 1, 3, 6]` it says p50 = 2 — a number of likes no post has ✔.
- **MySQL** has no percentile functions ✔. `ROW_NUMBER() OVER (ORDER BY x)` and `COUNT(*) OVER ()`, then pick
  the row with `rn = CEIL(p * n)` — the MySQL reference.
- **MongoDB**: `$percentile` (7.0+) has only `method: "approximate"` ✔. For exact nearest rank: `$sort` and
  `$setWindowFields` with `$documentNumber`, or compute it in the service.

Why percentiles at all? Because likes are heavy-tailed: one viral post makes the average meaningless. "p50 = 1"
says "half of your posts get at most one like" — that is the number an author can act on.

## 4. The index is a projection

The search cluster holds a copy of the data shaped for search. Keeping it right means answering three
questions.

### What changes a document

Not only the post. The document has the author's username and privacy and the post's like count; so:

| Event | Documents to rewrite |
|---|---|
| post created, edited, deleted | that post |
| like, unlike | that post |
| author renamed, went private or public | **every** post of the author |
| author deleted or restored | every post of the author (delete / write again) |
| a liker deleted or restored | **every post they liked** (`like_count` counts active likers) |

The last two rows are the ones that get forgotten: the `index-people` step checks them. A user with 100,000
posts renaming is 100,000 writes — stage 2 will ask how you spread them out.

**How the service notices.** Every write path that can change a document must mark the affected posts in the
**same transaction** as the change — otherwise a crash between the two loses the update forever:

- triggers (the PostgreSQL and MySQL references): impossible to forget a write path; the cost is hidden in
  every write;
- the application, inside the transaction (the MongoDB reference wraps each write path): explicit, but a new
  endpoint that forgets it is a bug nobody sees;
- CDC (Debezium on the WAL / binlog, MongoDB change streams): no code in the write path at all, but a separate
  system to run — and a rename is still one change that must become 100,000 documents somewhere.

### Send the state, not the event

The worker does not send "like_count + 1". It marks the post dirty and later reads **the current state** and
sends the whole document. Ten likes in a second become one row and one write; a retry sends the latest state,
not a stale event; a missed event is repaired by the next one. One row per post — not one per change — is what
keeps a viral post from flooding the cluster.

### Versions: when writes overtake each other

With retries and parallel senders, an old write can arrive after a new one. The cluster keeps the highest
version and ignores the rest — but only if the versions grow:

- **PostgreSQL**: a sequence. `nextval` never goes back and is not rolled back with the transaction ✔ — gaps
  are fine. But its order is the order of the **calls**, not of the commits, so **where** the version is taken
  matters. If the writing transaction takes it: A edits a post — its first trigger marks the post in the outbox
  and holds that row; B changes the same post through another row (a like, the author) and takes 3, then waits
  for the outbox row; A's next statement marks the post again and takes 4; A commits, the worker sends A's
  document with 4; B writes **3** and commits — the newest state goes out with the lower version and is rejected
  as stale, for good ✔ (two sessions, PostgreSQL 17). `ON CONFLICT DO UPDATE SET version = nextval(...)` takes it
  under the row lock (B gets 5 ✔) but not for a new row: `VALUES (nextval(...))` runs before the insert takes any
  lock. The reference takes the version **in the worker, when it leases the row**: a change only marks the post
  (`version = NULL`), the lease takes `coalesce(version, nextval(...))` — every change the lease will read has
  committed before that call, a later change clears the version again and the next lease gets a higher number,
  and a retry of an unchanged post keeps its version (to the cluster it is the same write again — the mock fails
  "the first N attempts of a version", and a new version per retry would never get through).
- **MySQL** has no sequences: the reference keeps a row per post with a counter `version = version + 1` and the
  last acknowledged `sent`. The row lock on it orders concurrent changes of one post.
- Time is a bad version: two changes in the same microsecond, or two servers with different clocks, and the
  newer change loses.

`409` means "the cluster already has this or newer" — done, not an error. A service that retries on 409
retries forever (see below).

The order of operations in the worker matters: **lease, then read the state, then send**. If the state is read
before the version is taken, a change can slip in between and be sent with an older version — and then be
ignored as stale.

### The cluster fails

Everything above works the same when the cluster is down: the dirty rows wait, the worker backs off (0.2 s,
0.4 s, … at most 2 s here, so a cluster that is back is noticed in seconds), and the API never calls the
cluster. The test checks that requests stay under a second while the cluster is down or answering in 3 seconds.
"Failed after the write was applied" is the case that needs versions: the retry gets 409, which is success.

## What the tests cannot see

- **Retrying on 409.** The document is right, so no test fails — but the worker sends the same write every two
  seconds until the post changes again. Only the cluster's log shows it (`./poly mock logs search`).
- **Blocks in the trends.** A block removes the follows both ways (lab 03), so a blocked author leaves the
  network by itself; a trends query without the visibility check gives the same answer. It would not if the
  network were defined differently — keep the check.

## Interview questions

1. How do you search by a prefix of any word of a name? Which index, in your database?
2. "Trending in the last 24 hours": compute on read or precompute? What changes for "trending in your network"?
3. p50 of likes: what does your database return — and is it a value that exists?
4. You keep an external index in sync. What makes a document change? How do you guarantee it is not lost?
5. Writes to the index arrive out of order. What makes the final state right?
6. A user with 100,000 posts renames. What happens in your system?
