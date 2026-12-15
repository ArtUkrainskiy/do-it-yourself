# 03 — Walkthrough: follows, private accounts, blocks

> ✔ marks a claim about a database that was checked live on PostgreSQL 17, MySQL 8.4 and MongoDB 8.0. In stage 2 every
> number comes from a measured run.

Read this **after** the lab is green. There is more than one right answer; here are the decisions and the
traps behind them.

## 1. One table for follows and requests

`follows(follower_id, target_id, status, requested_at, followed_at)`, primary key `(follower_id, target_id)`.

- A request and a follow are **the same pair of users in different states**. Two tables make "follow again
  while a request is pending" and "approve" a move between tables, and make the uniqueness of the pair
  something you have to guarantee across two tables.
- The cost: every query that means "followers" must say `status = 'following'`. Forget it once and a
  pending request opens private posts, counts as a follower or as a mutual friend. The tests check each of
  these separately.
- `CHECK (follower_id <> target_id)` keeps self-follows out even if the API check is lost.
- **Mongo**: a separate `follows` collection with a unique index on `{follower, target}`, not an array of
  followers inside the user — a celebrity's array would hit the 16 MB document limit and every follow would
  rewrite it.

## 2. Two directions, two indexes

"My followers" is `WHERE target_id = ?`, "whom I follow" is `WHERE follower_id = ?`. The primary key
`(follower_id, target_id)` covers only the second. The first needs its own index:
`(target_id, status, followed_at desc)` — filtered by `status`, sorted by `followed_at`. The same shape for the
other direction: `(follower_id, status, followed_at desc)`.

Equal `followed_at` is real here: going public approves every pending request in **one statement**, and
✔ Postgres `now()` is the same for the whole transaction, ✔ MySQL `NOW(6)` for the whole statement. The
contract breaks ties by username, and the test pages through such a tie. The username lives in `users`, so
the index cannot give that order: the DB sorts the rows within a tie (cheap — ties are short). A tie-break
by the follower's id would come straight from the index; the contract chose a readable order instead.

## 3. Idempotent follow, without a race

`POST /users/{u}/followers` twice is "nothing changes, 200 with the current status". Check-then-insert races
with itself (two taps on the button → a duplicate key → 500). Let the unique key decide:

- **Postgres**: `INSERT … ON CONFLICT DO NOTHING RETURNING status` — a row means "created", no row means
  "already there", then read the existing status.
- **MySQL**: `INSERT IGNORE` (it also turns other errors into warnings — be careful) or
  `INSERT … ON DUPLICATE KEY UPDATE follower_id = follower_id` and look at the affected rows ✔: 1 — inserted,
  0 — already there and unchanged, 2 — an existing row was updated (if the `UPDATE` part changes something).
  ✔ Only without the `CLIENT_FOUND_ROWS` connection flag: with it, "already there" also reports 1, the same as an
  insert. Some drivers set it by default (Connector/J does unless `useAffectedRows=true`) — check yours, or re-read
  the row.
- **Mongo** ✔: `updateOne({follower, target}, {$setOnInsert: …}, {upsert: true})` and look at `upsertedId`
  (`null` when the relation already existed).

The account can go private between the moment you read `is_private` and the insert. The reference
implementation locks the target row (`SELECT … FOR UPDATE`); the `PATCH` that changes `is_private` takes
the same lock, so the two cannot interleave.

## 4. Going public approves every request at once

One `UPDATE follows SET status = 'following', followed_at = now() WHERE target_id = ? AND status = 'requested'`
**in the same transaction** as the `PATCH` of the user. A celebrity with 100,000 pending requests turns this
into a big write; stage 2 will make you think about doing it in batches or in the background, and what the
API should say in the meantime.

## 5. Blocks: a separate table, and they cut both ways

`blocks(blocker_id, blocked_id, created_at)` — not a third `status` of `follows`. A block and a follow can
both be about the same pair, and in different directions: A follows B, then B blocks A.

What a block does, and how the tests catch each part:
- deletes follows **and requests** in **both** directions — in the same transaction as the insert into `blocks`;
- hides the blocker from the blocked user: profile, posts, lists, relationship → 404, as if the user
  did not exist (a 403 would tell them they were blocked);
- hides posts in **both** directions: the blocker does not see the blocked user's posts either;
- unblocking removes the block row only; the follows are gone for good.

"Is there a block between X and Y in either direction" is two point lookups, and the primary key
`(blocker_id, blocked_id)` serves both. The reverse index `(blocked_id, blocker_id)` is for "everyone who
has blocked me" — the set you load to filter feeds and lists (section 6).

## 6. Visibility depends on the viewer

The rule from the contract, as a predicate on the author `u` of a post, for a viewer `:v`:

```sql
u.deleted_at IS NULL
AND NOT EXISTS (SELECT 1 FROM blocks b
                WHERE (b.blocker_id = u.id AND b.blocked_id = :v)
                   OR (b.blocker_id = :v AND b.blocked_id = u.id))
AND (NOT u.is_private
     OR u.id = :v
     OR EXISTS (SELECT 1 FROM follows f
                WHERE f.follower_id = :v AND f.target_id = u.id AND f.status = 'following'))
```

- Put it in **one place** in the code and use it in all five post endpoints. Copies drift: a typical bug is
  a search that still uses the lab 02 rule.
- For an anonymous viewer it collapses to `NOT u.is_private` — build the predicate per request, do not
  pass `NULL` into `= :v` and hope.
- In a hashtag feed the `EXISTS` run per candidate post. At stage 1 any plan is fine; at stage 2 a viral
  hashtag full of private authors makes it visible. Alternatives to think about: pre-load "the private
  authors I follow" and "the users with a block between us" for the viewer (usually small sets) and filter
  with them.
- **Mongo**: there are no joins in a `find`. The usual design is to resolve the viewer's sets first
  (whom they follow, blocks both ways) and filter with `$in` / `$nin` on `author`, plus `author_private`
  denormalised into posts the same way `author_active` was in lab 02. Then going public has to update the
  author's posts — in a transaction with the user.
  ✔ Watch out for posts written **before** the field existed: `{author_private: false}` does not match a
  document without the field (in a test, 1 of 2 public posts was found), while `{author_private: {$ne: true}}`
  does — and is worse for indexes. Backfill the field when you add it.

## 7. Counters: the same for everyone

Hashtag counters count public authors only, whoever asks. A counter that depends on the viewer cannot be cached or stored
once for all. One that counts private posts leaks: "the tag has 5 posts, I see 3" tells you someone private uses it. A small
gap of this kind remains: posts of people who blocked you are counted and not shown.

Followers count: `count(*)` over the index is fine at stage 1. A stored counter is the usual answer at
scale, and then every event that changes it must update it: follow, unfollow, approve, the target removing a
follower, a block, going public, **a follower or followee being deleted and restored**. The tests check deleted and restored followers for that reason.

## 8. 403 or 404

- A **hidden** user (deleted, or has blocked you) → 404: they do not exist for you.
- A **private** user you do not follow → 403 `private` for their posts, stats and lists: the profile itself
  is visible (the app shows "This account is private"), so pretending it does not exist would be a lie.
- A user **you** have blocked → 200 with nothing in it: the profile is there, none of the posts are visible.
- A single **post** you may not see → 404, whatever the reason: a post id alone should not tell you whose it is.

## 9. Friends of friends

Suggestions: accounts followed by the people I follow, ranked by how many of them.

```sql
SELECT c.id, c.username, count(*) AS mutual
FROM follows a                                                          -- me → friend
JOIN users f   ON f.id = a.target_id AND f.deleted_at IS NULL
JOIN follows b ON b.follower_id = a.target_id AND b.status = 'following'  -- friend → candidate
JOIN users c   ON c.id = b.target_id AND c.deleted_at IS NULL
WHERE a.follower_id = :v AND a.status = 'following'
  AND c.id <> :v
  AND NOT EXISTS (SELECT 1 FROM follows x WHERE x.follower_id = :v AND x.target_id = c.id)  -- follow or request
  AND NOT EXISTS (SELECT 1 FROM blocks k WHERE (k.blocker_id = :v AND k.blocked_id = c.id)
                                          OR (k.blocker_id = c.id AND k.blocked_id = :v))
GROUP BY c.id, c.username ORDER BY mutual DESC, lower(c.username) LIMIT 10
```

- The middle of this join is "everyone my friends follow". 300 friends × 500 follows each is 150,000 rows to
  group for 10 answers. It is the classic query that is fast in a demo and slow in production; stage 2 will
  show by how much. The usual answers: precompute suggestions in the background, sample the friends,
  or cap the fan-out.
- "Followed by people you follow" is the same join with the candidate fixed: the intersection of "whom I
  follow" and "who follows them". Start from the smaller side.
- **Followers you know**, the full list behind that line, adds pagination to the intersection. Drive it from the
  target's followers in `followed_at` order (the cursor's order) and check each against "I follow them" with the
  primary key `(follower_id, target_id)`: the DB reads followers until the page is full. Driving it from "whom I
  follow" reads fewer rows when I follow few people, but then the rows come in the wrong order and all of them
  must be sorted. Which side is smaller is the whole question — and it changes per pair of users.
- A graph database would make the query shorter to write; it does not make 150,000 rows disappear.
- **Mongo**: `$lookup` from the viewer's follows into follows again, `$group` by target; or two queries and
  counting in the app. Both read the same middle.

## 10. `X-Viewer` and small things

- An unknown or deleted viewer is a 401 on every endpoint: resolve the header once, in middleware, before
  routing. Doing it in each handler leaves some endpoints that silently treat a bad viewer as anonymous.
- Header and path usernames are case-insensitive, like in lab 01.
- `DELETE /users/{u}/followers/{f}` has two legitimate callers (`u` removes a follower, `f` unfollows) and
  everyone else gets 403 — check the viewer is one of the two before touching the row.

---

## Interview questions

1. How would you store follows for a network with accounts of 100M followers? Which indexes, which shard key?
2. One table for follows and requests, or two? What breaks with each?
3. How do you make "follow" idempotent and safe against double taps without a race?
4. Followers count: compute or store? List every event that must update a stored counter.
5. How do you filter a feed by "visible to me" when visibility depends on private accounts, follows and
   blocks in both directions? What does it cost per post, and how do you make it cheaper?
6. Why 404 for a user who blocked you, but 403 for a private account?
7. Friends-of-friends suggestions: write the query. Why is it slow at scale, and what do real products do instead?
8. An account with 100,000 pending requests goes public. What does your implementation do, and how long does
   it hold locks?
9. "Followers you know" with a cursor: which side of the intersection do you start from, and when does that
   choice flip?

# Stage 2: 1.2 million follows

At stage 1 every query was right. Stage 2 asks what they cost when the graph has the shape of a real one: a few
accounts that everybody follows, people who follow thousands, private accounts with a queue of requests.

At 40 requests a second the p99 went from 52 to 17 ms in PostgreSQL, from 547 to 46 ms in MySQL, from 1,875 to 60 ms in MongoDB.
Reads got faster by moving work to writes, and the writes pay: deleting a user with 8,515 followers went from 6 ms to
0.87 s in PostgreSQL. PostgreSQL was fine at this scale already (50,000 users fit in memory), but the same queries over a
graph ten times bigger read ten times more rows: watch the rows read, not the milliseconds. The full tables and how
they were taken are in the [appendix](#appendix-the-stage-2-numbers).

```bash
./poly db reset
./poly import social/03            # users, posts, then follows and blocks (POST /import/{follows,blocks}); resumable
./poly snapshot save               # social-03-s-1-<engine>
./poly load social/03 --label "what I changed"
./poly snapshot restore            # restart your service, re-apply your migrations
./poly load social/03 --label "after"
./poly report --compare <the run before>
```

The dataset (scale s): 50,000 users, 420,029 posts, **1,202,686 follows** (34,978 of them pending requests) and 2,311
blocks. People follow their community and the popular accounts: the median user follows 13, the 99th percentile 167,
the busiest 1,603. The most followed account has 11,125 followers, is private and has 3,735 requests waiting; the next
ones have 9,125 and 8,515. The import contract for the new entities is in `tracks/social/stage2/import.yaml`.

## S1. Join after the limit: user lists

> **Lesson.** Take one page from the index first, join after. Joining first reads every follower to show twenty.

A page of followers is "the 20 newest follows of this account, with usernames". The order is `followed_at`, then the
username — a column of `users`. Whether the database reads 21 rows or all 9,125 depends on whether it can join after
taking the page.

- **PostgreSQL** can: `Index Only Scan` on `(target_id, status, followed_at)`, a nested loop into `users`, and an
  `Incremental Sort` that sorts only within equal `followed_at` — 22 rows read for an account with 9,125 followers.
  But follow requests are ordered by `requested_at`, which was in no index: all 3,735 requests and a `users` lookup
  each, 17 ms with a warm cache, 151 ms cold. A partial index `(target_id, requested_at DESC) WHERE status = 'requested'`
  → 3 ms.
- **MySQL** has no incremental sort: it joins all 3,735 rows and sorts them (25 ms warm, 691 ms p99 under load). Cut
  the page on `follows` first and join after: find the `requested_at` of the 2 × (limit + 1)-th row after the cursor
  (an index range), take the rows at or after it — ties included — join `users`, sort, cut. If deleted users
  dropped too many, run it again without the edge. All 89 pages of the 9,125 followers, 100 at a time, came out
  the same as one full sort.
- **MongoDB**: the stage 1 pipeline did `$lookup` into `users` for every follower, *then* `$sort` and `$limit` —
  1.3 s per page of a big account under load. Walk the index in order with `find().sort()`, look up the users of
  one page.

## S2. Counters

> **Lesson.** A stored counter is only as right as the list of events that change it. Lock the rows in one order, and retry
> deadlock victims anyway.

`followers_count` counted on every profile view: 24 ms for the account with 9,125 followers in PostgreSQL; in MongoDB
the stage 1 reference pulled 9,125 ids into the application and counted them with `$in` (p99 1.1 s under load). A
stored counter makes the read a field. Then every event that changes it must change it, **in the same transaction**:
follow (not a request), unfollow, approve, remove a follower, a block (both directions), going public (all pending
requests at once), and — because deleted users are not counted — **deleting or restoring either side**.

- That last one is the bill: deleting a user with 8,515 followers now updates 8,515 rows (6 ms → 0.87 s in PostgreSQL).
- Two users, two counters, two rows to lock per follow. Lock them in id order and "A follows B" and "B follows A" at
  the same time cannot deadlock. That does not cover a statement that already holds one user's row: a deletion or
  going public updates the user first, then the others; a follow locks its target before it inserts. In a race
  of 1,800 requests on 12 popular accounts (follow, unfollow, block, privacy, approve, delete — 8 at a time),
  PostgreSQL rolled back 13 transactions as deadlock victims and MySQL 21. A victim is rolled back whole: **retry
  it** (the references retry up to 5 times). After the race every counter matched a recount on all three.
- **PostgreSQL**: statement-level triggers with transition tables (going public is one statement of 3,735 rows: one
  update per user, not 3,735 updates of the same row). **MySQL**: row triggers on `follows`; a deletion of a user
  is application code — a MySQL trigger cannot update the table it fired on, and a user's deletion is an `UPDATE
  users`. **MongoDB**: the counters in the user document, changed in the request's transaction; a write on the same
  document is a write conflict, retried by `with_transaction`.
- A popular account's row is now written by every follow of it. At 10 follows per second that is nothing; at
  10,000 it is the same hot row as a viral hashtag in lab 02 — and lab 04 is about that.

## S3. Visibility per viewer can break the index walk

> **Lesson.** A join that says "visible to me" can make the planner abandon the index order. The viewer's own sets are small: read
> them first and filter by them.

The hashtag feed is lab 02's index walk plus lab 03's "visible to me": no block in either direction, and a private
author only if I follow them. In MySQL the `NOT EXISTS` on blocks became a hash antijoin, the plan stopped walking
`(tag, created_at)` and read all 12,457 posts of `#music` to sort them (2.5 s with a cold cache). The viewer's sets
are small — whom they blocked or were blocked by (usually nothing), the private accounts they follow (dozens) —
read them once per request and filter with `author_id NOT IN (...)` and `NOT is_private OR author_id IN (...)`: the
walk is back, p99 1,161 → 51 ms. MongoDB had no joins to begin with: its stage 1 already resolved the sets first.

## S4. Friends of friends

> **Lesson.** The middle of a friends-of-friends join is the cost. If the answer must be exact you cannot skip it, but you can stop
> touching other tables for every row of it.

Suggestions read everything the viewer's followees follow: for a viewer who follows 1,034 accounts 23,663 rows in
the middle of the join, grouped into 13,620 candidates, for 10 answers. The middle stays — the contract asks for exact
`mutual` counts. What can go:

- **The table visits** (PostgreSQL). The plan was index-only, yet it fetched the table 8,458 times: after a bulk
  load the visibility map is empty until a `VACUUM`. 327 ms → 89 ms after `VACUUM (ANALYZE) follows`. Run it after an
  import; autovacuum gets there, some time later.
- **A `users` lookup per row of the middle.** Count over `follows` alone, take the candidates whose count can still
  make the top — at least the count at position 3 × limit; ties stay — and look up `users` (deleted, blocked,
  username for the tie-break) only for those. If deleted users ate the margin, count again without the cut. 89 →
  58 ms, the same answers for 43 viewers. In MongoDB the `$lookup` per candidate before the `$sort` was the cost:
  `$setWindowFields` with `$rank` keeps the ties at the cut, then the lookup — p99 2,726 → 95 ms.
- What products do: compute suggestions in the background, sample the followees, drop the accounts everybody
  follows. Each one changes the answer; here the contract would have to say so.

## S5. One change, thousands of rows

> **Lesson.** One click can change thousands of rows. As one transaction it holds locks for seconds (and in MongoDB may never
> finish); in batches it needs a record of its progress and a rule for readers in between.

Going public approves every pending request at the moment of the change. For 3,735 requests in PostgreSQL that is
one `UPDATE` of 3,735 rows (every row is a new version in three indexes, and the trigger moves 3,735 counters) plus the
hashtag counters of the account's 1,120 posts. On a warm cache it is about half a second. Right after a restart it is 1.7–1.9 s:
the requests of one account are spread over the whole table, and 10,000 pages have to come from the disk first. All that
time the request holds the user's row and every changed row. 100,000 requests would be tens of seconds of that. Going private, deleting, restoring touch every post of
the author (`author_private`, `author_active` are copied into posts in MongoDB) and every follower's counter.

In MongoDB the stage 1 design did not survive it. Going private for an account with 2,815 posts is one transaction
over 2,815 posts and 2,824 hashtag counters. WiredTiger (a 0.25 GB cache here) rolled it back "because of cache
overflow"; `with_transaction` takes that for a transient error and runs it again — 34 times in the 90 s the client
waited (it keeps trying for 2 minutes).
While it retried it held the write tickets: 96 other operations waited in the queue, `killOp` marked them killed
and nothing happened, only a restart of `mongod` cleared it. MongoDB's own advice is to keep a transaction under 1,000
documents.

The reference splits it:
- the request's transaction changes the user document and records the work (a `fanout` document: what, for whom,
  since when);
- after the commit the work runs in batches — 200 posts or 400 relations — each in its own transaction, which
  also records its progress in the `fanout` document: a crash between batches neither skips nor repeats one, and the
  next start finishes it;
- while posts are behind their author, readers filter that author's posts by id (a few ids): nobody sees a post its
  author has just closed.

The cost is atomicity: during those seconds the counters are partly moved. And big transactions lose to small ones:
in the same race MongoDB ended with exact counters, but 30 of 1,800 requests waited more than 30 s — a batch of 400
documents conflicts with any follow of the same popular accounts and loses again and again, while PostgreSQL and MySQL
just queued on the row locks: no request waited 30 s there. The whole race took 3.4 minutes in MongoDB.

## S6. Left for you

- Scale m or l: 10 and 40 times the users, and the most followed accounts grow almost as much. Which of the numbers above
  grow with them?
- Approvals in the background with a state the API can show ("approving…") — the contract would have to allow it.
- Suggestions computed ahead of time and refreshed on follow; how stale may they be?
- The hot counter row of a celebrity: lab 04.

## Stage 2 interview questions

1. A follower list ordered by `followed_at`, then username, with a cursor. Why can PostgreSQL read 21 rows for an
   account with a million followers while MySQL reads a million, and how do you make MySQL read 21?
2. You store `followers_count`. List every event that must change it. What does deleting an account with a million
   followers cost, and what would you do instead?
3. Two follows in opposite directions deadlock on the counters. How do you order the locks, which cases does the
   order not cover, and what does the application do with a deadlock victim?
4. "Visible to me" turned a 20-row index walk into a scan of every post of the tag. Why, and how do you get the walk back?
5. Friends-of-friends suggestions with exact mutual counts: where does the time go, and what can you remove without
   changing the answer?
6. A private account with 100,000 pending requests goes public. What happens in your database, and how would you
   change the design?
7. Why did one MongoDB transaction over 5,000 documents hang the whole server, and what are the rules for big writes
   in MongoDB?

---

## Appendix: the stage 2 numbers

**How the numbers below were taken.** As in lab 02: the same machine (2 CPU, 3.8 GB; the DB capped at 2 CPU / 1 GB, k6
at 0.5 CPU), steps of 10, 20, 40 requests per second for 30 s after a 20 s warm-up, every run from the same snapshot.
The mix of `load/stage2.js`: profiles 18%, follower lists 12%, following 5%, followers you know 7%, relationship 12%,
suggestions 6%, author feeds 12% (half of them a private author read by a follower), hashtag feeds 10%, follow 10%,
unfollow 5%, follow requests 3%; every request has an `X-Viewer`, picked by how many accounts they follow; profiles are
picked by followers. *Before*: what you have at this point — lab 02 after its stage 2 plus the lab 03 stage 1
version of the author's reference implementations (they are not in the repository, to avoid spoilers).
*After*: their stage 2 version.

| p99 at 40 rps | before | after |
|---|---|---|
| PostgreSQL | 52 ms | 17 ms |
| MySQL | 547 ms | 46 ms |
| MongoDB | 1,875 ms | 60 ms |

| action, p99 at 40 rps | PostgreSQL | MySQL | MongoDB |
|---|---|---|---|
| profile (the counters) | 43 → 10 ms | 68 → 17 ms | 1,086 → 18 ms |
| followers | 10 → 8 ms | 84 → 18 ms | 4,663 → 28 ms |
| follow requests | 70 → 9 ms | 691 → 15 ms | 1,190 → 22 ms |
| suggestions | 95 → 27 ms | 453 → 66 ms | 2,726 → 95 ms |
| hashtag feed (per viewer) | 23 → 18 ms | 1,161 → 51 ms | 646 → 26 ms |
| relationship | 14 → 14 ms | 77 → 41 ms | 906 → 100 ms |
| follow | 9 → 10 ms | 15 → 15 ms | 558 → 38 ms |

The heavy writes are not in the mix: one request each, from the snapshot.

| one request | PostgreSQL | MySQL | MongoDB |
|---|---|---|---|
| going private, 2,815 posts | 0.16 → 0.38 s | 0.33 → 0.55 s | **never finishes** → 3.5 s |
| going public, 3,735 pending requests | 1.7 → 1.7 s | 2.5 → 3.1 s | **never finishes** → 2.8 s |
| deleting a user who follows 1,603 | 9 → 64 ms | 17 → 97 ms | 53 → 148 ms |
| deleting a user with 8,515 followers | 6 ms → 0.87 s | 10 ms → 0.72 s | 2.1 → 5.6 s |

These runs were made before the polygon's MySQL got `temptable_max_ram = 128M` and `MALLOC_ARENA_MAX=2` (lab 04), so your
MySQL is set up slightly differently.
