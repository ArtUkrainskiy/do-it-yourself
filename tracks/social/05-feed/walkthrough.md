# 05 — Walkthrough: home feed

> ✔ marks a claim about a database that was checked live on PostgreSQL 17, MySQL 8.4 and MongoDB 8.0.

Read this **after** the lab is green. There is more than one right answer; here are the decisions and the
traps behind them.

## 1. Fan-out on read: one query

```sql
SELECT p.* FROM posts p JOIN users u ON u.id = p.author_id AND u.deleted_at IS NULL  -- + lab 03 visibility
WHERE (p.author_id = $me
       OR p.author_id IN (SELECT target_id FROM follows WHERE follower_id = $me AND status = 'following'))
  AND p.created_at > now() - interval '30 days'
  AND (p.created_at, p.id) < ($cursor_at, $cursor_id)
ORDER BY p.created_at DESC, p.id DESC
LIMIT 21;
```

- It is exact: no lag at all, nothing to keep in sync. Everything lab 03 taught (visibility, blocks, deleted
  authors) applies as is. At stage 1 this is a complete, correct answer.
- The cost: the database reads **every** post of every followed account in the window and then sorts them
  (top-N heapsort) to return 21 ✔. Following 2,000 accounts that post daily is 60,000 rows per page view.
  Indexes `(author_id, created_at DESC, id DESC)` and `follows (follower_id, status, target_id)` make each
  piece cheap, but the work still grows with the number of follows.
- A better plan for the same SQL: for each followed author take only their newest 21 posts (`LATERAL … LIMIT
  21` over the author index), then merge. In PostgreSQL it reads at most 21 × follows rows instead of all
  of them. MySQL 8.4 ✔ reads every post of the author in the window before it cuts to 21 (lab 02 §9): there, send one query per
  author, or a `UNION ALL` of them. Mongo has no such join: read the followees' ids first, then `{author_id: {$in: ids}}` sorted by the
  `(author_id, created_at, _id)` index — the plan is `SORT_MERGE` over one index range per author, and it
  reads only the documents it returns (21 of 43 in the test data) ✔. That holds for up to 200 authors: ✔ with 201 the plan
  becomes a blocking `SORT` over all of their posts (`internalQueryMaxScansToExplode`). For someone who follows 2,000, split the
  ids into groups of 200 and merge the results.
- `requested` vs `following`: a request only exists for a private account, whose posts are hidden anyway
  (lab 03). Forgetting `status = 'following'` changes nothing visible here, but it does in lab 03.

## 2. Fan-out on write: the feed is precomputed

On every new post, put its id into a per-follower list; a read is a range lookup. The reference does it with a
Valkey sorted set per user: `feed:<user>`, score = `created_at` in milliseconds, member = post id.

| Event | What happens to the feeds |
|---|---|
| new post | `ZADD feed:<f> <created_at> <post>` for every follower `f` |
| post deleted | `ZREM` from every follower's feed |
| V follows A | backfill: A's posts from the last 30 days into V's feed |
| V unfollows A (or is removed, or a block cuts the follow) | remove A's posts from V's feed |
| user deleted / restored, block, privacy | **nothing** — checked at read time |

- **The score is `created_at`, not the time of the event.** An imported post from a week ago must sit a week
  down. With the event time as the score, the reference returned the right posts but paged them wrongly.
- **Store ids, not posts.** The text, counters, `liked_by_me` and the author's name must always be current.
  A feed of ids is hydrated from the DB (one `WHERE id = ANY(...)`) on every read; a feed of copies is stale
  the moment someone likes a post.
- **The cache proposes, the DB decides.** Some changes are rare but touch huge sets: deleting a user would mean
  removing their posts from the feeds of all their followers, and restoring would mean putting them back. Don't.
  Filter the candidates at read time with the same visibility rules as lab 03 — deleted authors, blocks — and
  the fan-out only has to handle posts and follows.
- **Cap the list.** The reference keeps the newest 1,000 ids per user and the 30-day window bounds the
  backfill. The contract promises all 30 days, and a reader of many active authors has more than 1,000 posts in them: a page past the
  end of a full list must come from the database query (§1), or the feed ends early. No test goes that deep. A sorted set of 1,000 UUIDs is about 104 KB in Valkey; under 128 entries Valkey stores it as a
  compact listpack, ~5 KB for 100 ✔. With 64 MB that is about 600 full feeds — which is why the cache evicts,
  and why a cold feed must be rebuildable (§5).

## 3. Read your writes

Others may lag 5 seconds; you may not — you post and pull to refresh, and your post must be there. If your
own post reaches your feed through the queue, it will usually be there, and the tests will usually pass,
and once in a while it will not. The reference does not put your own posts through the queue at all: the read
merges "candidates from the cache" with "my own posts from the DB" in one query (`p.id = ANY($ids) OR
p.author_id = $me`). Other ways: write to your own feed synchronously before answering, or read from the DB for
a few seconds after a user writes (a "sticky" flag in the session).

## 4. Outbox: the post and the event, together

"Insert the post, then publish to the queue" has a gap: the process dies after the commit and before the
publish, and the post never reaches anyone's feed. Publishing first is worse: the event is out, the
transaction rolls back.

The reference writes the event into an `outbox` table **in the same transaction** as the change (here by
triggers on `posts` and `follows`, so no code path can forget it). A relay reads the outbox, publishes, and
deletes what it published. A crash between publishing and deleting publishes again: delivery is
**at least once**, so the consumer must be idempotent — `ZADD` and `ZREM` are.

- Order: Kafka keeps order inside a partition. Key the messages by the user whose feed changes (the follower
  for follow events) so one user's events are applied in order. Post events are keyed by the author and may
  overtake a follow event of a different key; the consumer reads the current followers from the DB when it
  applies a post, so a just-made follow is still seen.
- RabbitMQ and NATS JetStream give the same building blocks with other words: a durable queue / stream, an ack
  after the work is done, redelivery if not.
- Mongo has a different tool: **change streams** (the replica set in `./poly` exists for this) — the oplog is the
  outbox.

## 5. Cold feeds and an empty cache

A cache is not a database: `./poly cache reset` empties it, and Valkey here evicts the least recently used keys
when it is full. The reference treats a missing `feed:<user>` as "not built": the read builds it with the
fan-out-on-read query (§1), and the consumer skips users whose feed is not built (they will be built from the DB
when they come). A sentinel member marks a built but empty feed, so "nothing here" is not rebuilt on every
request.

There is a race in "skip if not built". The read takes its candidates from the DB; a post commits; the consumer sees no feed and
skips; the read stores the feed — without that post, for good. Mark the feed as "being built" **before** the read queries the DB,
and let the consumer add to feeds with that mark; the build then adds its ids to the list instead of replacing it.

## 6. Pages over a sorted set

The cursor is `(created_at, id)`, the same keyset as in lab 02. Over a sorted set: `ZREVRANGEBYSCORE feed
<cursor score> -inf` — with two traps:

- Scores are milliseconds; PostgreSQL and MySQL keep microseconds. Posts in the same millisecond have equal
  scores. The reference reads candidates by score and lets the DB order them exactly; a pure-cache feed must make
  the member order the tiebreaker (Valkey orders equal scores by member, reversed in `ZREVRANGE…` ✔) and use
  `(score, member)` as the cursor.
- An offset (`ZREVRANGE feed 20 39`) is not a position: two new posts on top and page 2 repeats two posts. The
  tests check this.

## 7. "N new posts" and milliseconds

`created_at` in the API has milliseconds; the DB has microseconds. The app sends back the `created_at` of the
top post, and the query `created_at > $since` counts that very post: `12:00:00.123456 > 12:00:00.123`. The
reference hit exactly this ✔. Compare what the API shows: `date_trunc('milliseconds', created_at) > $since`
in PostgreSQL, or `created_at >= $since + 1 ms` (which can use the index). Both miss a newer post from the same
millisecond: with a timestamp of that precision as the position, nothing can tell the two apart. Only a cursor with
the full value and the id can.

## 8. The celebrity problem — stage 2

Fan-out on write turns one post into as many writes as the author has followers. For 5 million followers that
is minutes of queue work and gigabytes of cache, for a post most of them will never scroll to. The standard
answer is **hybrid**: fan out on write for ordinary authors; for authors above a threshold, do not fan out, and
at read time merge "my precomputed feed" with "the newest posts of the celebrities I follow" (a short list,
read from the DB or from a per-author cache). Stage 2 of this lab (planned) will have such authors.

## Interview questions

1. Fan-out on read vs on write: what does each cost per post and per read? When do you switch?
2. Design the feed of a user who follows 5,000 accounts. What is the query, and what are its worst cases?
3. A celebrity with 50 million followers posts. Walk through your system. What is the hybrid approach?
4. What do you fan out, and what do you check at read time? Why not fan out user deletions?
5. The dual-write problem: you write to the DB and to Kafka. What can go wrong, and what is the outbox pattern?
6. At-least-once delivery: what does your consumer do with a duplicate? With events out of order?
7. Read-your-writes in an eventually consistent feed: three ways to do it.
8. The cache with the feeds is lost. What happens to latency and to the DB, and how do you protect the DB?
9. Cursor vs offset pagination over a feed that changes under the reader.
