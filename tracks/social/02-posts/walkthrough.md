# 02 — Posts and hashtags: walkthrough

> Read this **after** the tests pass (or when you are well and truly stuck).
> ✔ marks a claim about a database that was checked live on PostgreSQL 17, MySQL 8.4 and MongoDB 8.0. In stage 2 every
> number comes from a measured run.

Each section names the decision the lab forces, the trap the tests check, and how the three DBs differ.

---

## 1. Media: a table, a JSON column or embedded documents

The only thing you filter by is "the post has at least one video". Everything else is read as a whole,
in order. That is the classic case for storing the list **inside the post**.

- **Postgres.** `media jsonb` keeps the order and all fields. The filter is containment:
  `media @> '[{"kind":"video"}]'`, which a GIN index (`jsonb_path_ops`) supports. Alternative: a generated
  column `has_video boolean GENERATED ALWAYS AS (media @> '[{"kind":"video"}]') STORED` (the expression is
  immutable, so it is allowed) with an ordinary or partial index — cheaper than GIN when this flag is the
  only thing you filter by.
- **MySQL.** A `JSON` column; the filter is `JSON_CONTAINS(media->'$[*].kind', '"video"')` or
  `'video' MEMBER OF (media->'$[*].kind')`. A multi-valued index
  (`INDEX ((CAST(media->'$[*].kind' AS CHAR(5) ARRAY)))`, 8.0.17+) makes it indexable, **but only**
  `MEMBER OF`, `JSON_CONTAINS` and `JSON_OVERLAPS` use it — the same condition written through
  `JSON_SEARCH` or `LIKE` on the JSON text does not.
- **Mongo.** An embedded array `media: [{kind, url, ...}]`; `{"media.kind": "video"}` matches if
  *any* element matches, and an index on `media.kind` is multikey. This is the native case for documents.

A `post_media` table is not wrong, but every feed then becomes a join plus an aggregation back into a list.
Ask yourself: is there a query that needs a media item **without** its post? Here — no.

## 2. Extracting hashtags: the regex in your language is the trap

The contract defines tag characters by Unicode category: letters and marks (L, M), decimal digits (Nd), `_`.
The class you want is `[\p{L}\p{M}\p{Nd}_]`. `\w` is not it, and what it means depends on the language:

| Language | `\w` by default |
|---|---|
| Python 3 (`str`) | Unicode, but without marks: `#नमस्ते` stops at `नमस` (the test has it); includes `²` |
| JavaScript | ASCII only; use `/[\p{L}\p{M}\p{Nd}_]/u` |
| Java | ASCII only unless `Pattern.UNICODE_CHARACTER_CLASS` |
| Go (`regexp`) | ASCII only; use `[\p{L}\p{M}\p{Nd}_]` |
| PHP (PCRE) | ASCII only without the `u` modifier |

Lower-casing has its own trap: in Java `"I".toLowerCase()` on a Turkish locale gives `ı`. Use
`Locale.ROOT`. And "length in characters": `"😀".length` in JS is 2 (UTF-16 units), `len()` in Go
counts bytes. The tests post 2200 Cyrillic letters (4400 bytes) and 2200 emoji (4400 UTF-16 units).

Extract tags **in the app**, not in the DB: the rules are easier to test there, and they are the same
for all three DBs.

## 3. `café` ≠ `cafe`: collations

The contract says only case is normalised. The tags themselves are already lower case, so compare them
**exactly**.

- **MySQL.** ✔ The default `utf8mb4_0900_ai_ci` is accent-insensitive: `café = cafe` is true. A
  `PRIMARY KEY (tag, post_id)` then rejects the second tag of the post `#Café vs #cafe` — the reference
  implementation with the default collation answered that request with a 500 on a duplicate key. Where it
  does not crash, the counters and feeds of the two tags merge. The fix is a binary or accent-sensitive
  collation on the tag column: `tag VARCHAR(50) COLLATE utf8mb4_bin` (or `utf8mb4_0900_as_cs`).
  ✔ The same applies to **search**: `lower(text) LIKE '%cafe%'` under `ai_ci` finds `CAFÉ`, and the test checks
  that it does not. Lower-case `q` in the app and compare `LOWER(text) COLLATE utf8mb4_bin LIKE :q`.
- **Postgres.** The default collations are deterministic: `café ≠ cafe`. ✔ But `lower()` depends on the
  collation: under `C`, `lower('КОФЕ')` stays `КОФЕ`. This polygon's image uses
  `en_US.utf8`, so it works here — and that is exactly why it breaks on someone else's server.
  Lower-casing in the app avoids the question.
- **Mongo.** Comparison is binary by default. ✔ It breaks if you add an index collation with `strength: 1`
  (it ignores accents too: `cafe` after `café` is a duplicate key); `strength: 2` keeps accents and ignores case.
  ✔ And do not lower-case in the pipeline: `$toLower` handles **ASCII only** — `$toLower: "КОФЕ Café"` gives
  `"КОФЕ café"`.

## 4. Tags: link table or array; AND and ANY

- **Link table** `post_tags(tag, post_id)`.
  - ANY: `EXISTS (... tag = ANY(...))` / `IN`.
  - ALL: `GROUP BY post_id HAVING count(*) = n`, or `INTERSECT`, or one `EXISTS` per tag.
    `HAVING count(*) = n` relies on the tags in the request being **deduplicated** — `tags=a,A` is one tag.
- **Postgres array** `tags text[]` with a GIN index: ALL is `tags @> ARRAY[...]`, ANY is `tags && ARRAY[...]`.
  Short and indexable, but the counter and autocomplete then need `unnest`, and there is no index on
  "tags that start with a prefix" in an array.
- **MySQL JSON array** with a multi-valued index: ALL — `JSON_CONTAINS`, ANY — `JSON_OVERLAPS`.
- **Mongo** `tags: [...]` with a multikey index: ALL — `$all`, ANY — `$in`.

## 5. Visibility: a deleted author hides everything

This one requirement touches every query, and it is the main design question of the lab.

**Option A: join `users` everywhere** (`AND u.deleted_at IS NULL`). Correct and simple. At stage 1 it
costs nothing; at stage 2, a feed by hashtag will join millions of rows to filter out a handful.

**Option B: denormalise an `author_active` flag** onto posts (and onto `post_tags`, if you have it):
updated in the same transaction as deleting/restoring the user. Then partial indexes
(`WHERE author_active`, PG) or a leading column in the index make every feed cheap. The price: deleting a
user with 50,000 posts updates 50,000 rows. Interview question: **when is this denormalisation worth it?**

**Hashtag counters.** Counting on the fly (`count(*)` over visible posts) is always correct. A stored
`post_count` is cheap to read but must react to: a post created, deleted, **edited** (tags change), an
author deleted and **restored**. The tests check all five, and `last_post_at` after the newest post is deleted,
and that autocomplete forgets a tag whose last post is gone. Most bugs here are the last ones.

In Mongo, option A means `$lookup` on every query — a strong push towards option B (an `author_active`
field in the post document).

## 6. Feeds and the cursor

The order is `(created_at desc, id desc)`. Imported posts make **equal `created_at` normal**, and the test
creates three of them.

- The cursor must carry both values, and the condition is a row comparison:
  `(created_at, id) < (:c, :id)`.
  - **Postgres** uses an index on `(created_at, id)` for the row comparison directly.
  - **MySQL** ✔ (8.4) does not turn the row comparison into a range: it reads the index from the newest
    entry and filters. With LIMIT 20 page one is instant, but a deep page read 48,580 index entries out of
    50,000; the written-out form `created_at < :c OR (created_at = :c AND id < :id)` read 20.
  - **Mongo**: `{$or: [{created_at: {$lt: c}}, {created_at: c, _id: {$lt: id}}]}`, sorted by
    `{created_at: -1, _id: -1}`.
- **Precision.** The cursor must hold the timestamp with the same precision as the DB, or the boundary
  post is lost or repeated. ✔ MySQL `DATETIME` without `(3)`/`(6)` **rounds** to the second (`.700` → next
  second, `23:59:59.7` → next day); ✔ Mongo `Date` keeps milliseconds and silently drops the rest; a cursor that formats PG's microseconds as milliseconds skips posts.
- **Indexes.**
  - Author feed: `(author_id, created_at desc, id desc)`.
  - Hashtag feed: with `post_tags(tag, post_id)` the DB finds all posts of the tag, then sorts them.
    For a hashtag with a million posts that is a million-row sort for 20 rows. The fix is to **copy
    `created_at` into `post_tags`** and index `(tag, created_at desc, post_id desc)`. A typical
    "denormalise for the read path" decision; stage 2 makes it visible.

## 7. Search

- **`q` is a substring**, not words. A B-tree does not help `LIKE '%…%'`.
  - **Postgres** ✔: `pg_trgm` and `GIN (lower(text) gin_trgm_ops)` support `LIKE`/`ILIKE` with a leading `%`
    for 3+ characters; for `'%co%'` the plan falls back to a sequential scan (the contract allows 2 characters).
  - **MySQL** ✔: `FULLTEXT` is word-based, not substring: `AGAINST('offee')` finds nothing where
    `LIKE '%offee%'` finds 515 rows. The `ngram` parser comes closer. Without it — a full scan.
  - **Mongo**: an unanchored `$regex` cannot use an index efficiently; a `text` index is word-based.
- **Literal `q`.** Escape `%`, `_` and the escape character for `LIKE`; in Mongo, escape **every** regex
  metacharacter (`.`, `*`, `(`…). An unescaped `.` is the classic one, and the test sends `q=y.in`.
- **`from` with an offset.** `2023-03-02T03:00:00+03:00` is the same instant as `00:00Z`. Parse it
  as an instant. In a URL the `+` must be `%2B`, or it becomes a space.
- **The range is half-open** `[from, to)`: consecutive ranges do not double-count the boundary.
- **Several filters at once** — which index does the DB pick? At stage 1 any plan is fast. Look at
  `EXPLAIN` anyway, and write down your prediction for stage 2.

## 8. Author statistics

- **Day and week in UTC.** ✔ `created_at::date` in Postgres uses the **session** `TimeZone`
  (`2024-01-07T22:00Z` is 7 Jan in UTC, 8 Jan under `Europe/Moscow`); ✔ so does `DATE()` on a MySQL `TIMESTAMP`
  (a `DATETIME` is not converted at all). If a driver or pool sets a local time zone, posts move to another day.
  Be explicit: `(created_at AT TIME ZONE 'UTC')::date` (PG); a `DATETIME` stored in UTC, or
  `CONVERT_TZ` (MySQL); `$dateTrunc` / `$dateToString` with `timezone: "UTC"` (Mongo). The test has two
  such posts: `01:00+03:00` on 6 Jan belongs to 5 Jan, and `01:00+03:00` on **Monday** 8 Jan is still
  **Sunday** 7 Jan in UTC — the previous week. Those posts catch a service that stores local wall-clock time;
  they cannot catch a session time zone, because this polygon's DBs run in UTC. Check that one yourself.
- **Weeks start on Monday.**
  - PG `date_trunc('week', …)` is ISO — but on a `timestamptz` it truncates in the session time zone too.
  - ✔ MySQL `YEARWEEK()` and `WEEK()` default to mode 0 — weeks **starting on Sunday**. Use
    `date - INTERVAL WEEKDAY(date) DAY`.
  - ✔ Mongo `$dateTrunc: {unit: "week", startOfWeek: "monday"}` (the default is Sunday).
- **Empty weeks.** `GROUP BY` returns only weeks that have rows. Generate the series and `LEFT JOIN`:
  `generate_series` in PG; a recursive CTE in MySQL; `$densify` (5.1+) in Mongo — or fill the gaps in the app,
  which is perfectly fine.
- **The longest streak** is the gaps-and-islands problem: `day - row_number() over (order by day)` is
  constant inside a run of consecutive days. Group by it, take the longest, ties → the latest.
  MySQL 8 has window functions; Mongo has `$setWindowFields` with `$documentNumber` — or the app.
  Deduplicate days first (two posts on 15 Jan are one day).
- **Top 5 tags**: `GROUP BY tag ORDER BY count desc, tag LIMIT 5`. Without the second key the order of
  equal counts is random, and a test that passes today fails tomorrow.

## 9. The digest: top-N per group

"The latest 3 posts for each of these tags."

- **One query per tag** in the app (N+1). For up to 20 tags it is honest and predictable. Know its limits.
- **`LATERAL`**: for each tag, a `LIMIT 3` subquery on `(tag, created_at desc, post_id desc)`.
  - **Postgres** ✔: an index-only scan of exactly 3 rows per tag. Cost ∝ tags × N, regardless of how popular
    the tag is.
  - **MySQL** ✔ (8.4): the same query reads **the whole group** and sorts it ("limit input to 3 rows per chunk"):
    10,000 index entries for a tag with 10,000 posts, even with a `DESC` index. The same subquery outside
    `LATERAL` reads 3 entries backwards. On MySQL, send one query per tag (or a `UNION ALL` of them).
- **`ROW_NUMBER() OVER (PARTITION BY tag ORDER BY …)` then `WHERE rn <= 3`**: ✔ reads **all** posts of every
  requested tag, numbers them, then throws almost all of them away (PG: 20,100 rows read and sorted for 6 returned). Fine on small data, terrible for a
  viral tag. A frequent interview question: why is LATERAL faster here?
- **Mongo**: `$sort` + `$group` with `$topN` / `$firstN` (5.2+) still scans all matching posts; per-tag
  queries or `$unionWith` with `$limit` per tag behave like LATERAL.

## 10. Related hashtags: co-occurrence

"Which tags appear together with `#coffee`" is a self-join of the tag relation with itself on the post:

```sql
SELECT t2.tag, count(*) AS posts
FROM post_tags t1
JOIN post_tags t2 ON t2.post_id = t1.post_id AND t2.tag <> t1.tag
JOIN posts p ON p.id = t1.post_id  -- + visibility
WHERE t1.tag = 'coffee'
GROUP BY t2.tag ORDER BY posts DESC, t2.tag LIMIT 10
```

- The cost is "all posts with `#coffee`" × "tags per post", then a group-by — for a viral tag that is millions of
  rows for 10 answers. The same shape as top-N per group: correct and cheap at stage 1, the first thing to
  precompute at stage 2 (a `tag_pairs(tag, other, posts)` table updated on write, or a periodic batch).
- **Arrays** (PG `text[]`, Mongo): `unnest` / `$unwind` the tags of the matching posts and group. With an array the
  query reads the post once; with a link table it reads the link rows twice. Either way the middle is the same size.
- The pair is not symmetric in rank: `#coffee` may be the top related tag of `#latte`, while `#latte` is tenth for
  `#coffee`. The test checks both directions.
- A post edit changes pairs, and so does a hidden author. Counting on read gets this for free; a stored pairs
  table must react to all of it — the same list as for `post_count`.

## 11. Small things that are 500s in disguise

- A malformed id in the path (`/posts/not-an-id`): PG throws `invalid input syntax for type uuid`,
  Mongo `ObjectId()` throws on a bad string. Validate before querying → 404.
- `PATCH` with an invalid field must not save the valid ones — a transaction, or validate everything
  before writing.

---

## Interview questions

1. You need "posts that have all of the tags A, B, C". Give three ways to write it with a link table and say
   which one depends on deduplicating the input.
2. Why does `(tag, post_id)` as the only index make the feed of a popular hashtag slow, and what do you change?
3. A user with 100,000 posts is deleted. You keep a denormalised `post_count` per hashtag. What must happen,
   in which transaction, and what are the alternatives?
4. `WHERE text ILIKE '%coffee%'` on 10 million rows. What can make it fast in PG, MySQL, Mongo — and what can't?
5. Keyset pagination by `(created_at, id)`: why is `created_at` alone not enough, and what goes wrong
   if the cursor has less precision than the column?
6. How do you return weeks with zero posts from a `GROUP BY` query?
7. Find the longest run of consecutive days with posts in SQL. Explain why `day - row_number()` works.
8. `LATERAL` vs `ROW_NUMBER() OVER (PARTITION BY …)` for top-N per group: when is each better? Why might
   `LATERAL` not help in MySQL, and how do you check?
9. In MySQL, why can `UNIQUE (tag)` reject `cafe` after `café` was inserted? How do you fix it without
   losing case-insensitive search elsewhere?
10. `created_at::date` gave different answers in staging and production. What happened?
11. "Related hashtags": write the query. What does it cost for a viral tag, and what would you precompute?

# Stage 2: 420,000 posts

Stage 1 asked "is it right?". Stage 2 asks "does it stay right and fast when the history is there?" Nothing new in the contract except the
import; the same queries now run over years of skewed data — and most stage 1 designs that pass every test fall over. At 40 requests a second
the stage 1 references had a p99 of 4–6 s in PostgreSQL and MongoDB and failed 98% of the requests in MySQL; after the changes below
the p99 was 106, 382 and 146 ms. The full tables and how they were taken are in the [appendix](#appendix-the-stage-2-numbers).

```bash
./poly import social/02            # dataset s: 50,000 users, 420,029 posts, ~900,000 hashtag links; resumable
./poly snapshot save               # once; then every experiment starts from the same data
./poly load social/02 --label "what I changed"
./poly snapshot restore              # schema and indexes come back too: restart your service, re-apply your migrations
./poly load social/02 --label "after"
./poly report list                   # the runs, with their labels
./poly report --compare <the run before>
```

The import is `POST /import/{users,posts}` (`tracks/social/stage2/import.yaml`): ids come from the dataset, a batch may be sent again,
answer `{"accepted": N}` for all N lines. How to load fast is yours to decide.

Cheap requests were slow too (opening a post: 2 s), but not by themselves: they waited behind the slow ones. One query that holds the
CPU for 3 s slows down everything else; fix the expensive ones first, then look again.

## S1. Find the cost: the report, then the plan

> **Lesson.** Do not guess. Take the statement with the largest total time and compare the rows it was expected to read with the
> rows it read.

`poly report` lists the statements by total time (pg_stat_statements, performance_schema digests, the Mongo profiler) and the number of
statements per HTTP request. Take the first one, run it with real parameters under `EXPLAIN (ANALYZE, BUFFERS)` / `EXPLAIN ANALYZE` /
`.explain("executionStats")`, and compare **rows estimated with rows read**. Three things were behind all of stage 1's slowness here:
counting on read, walking the wrong index, and an optimizer that guessed wrong.

## S2. Counting on read does not scale

> **Lesson.** A count on read grows with the history, not with the answer. A stored counter fixes the read; the work is finding
> every event that changes it, and the hot row it creates.

Autocomplete, the digest and `GET /hashtags/{tag}` count public posts per tag on every request. With `prefix=t` that is 73,000 links
joined to posts and authors: 187 ms in PostgreSQL for one request on an idle machine; in MongoDB 3.5 s on average under load (the two
are not comparable). It grows with the history, not with the
answer (ten tags).

**Counters.** `hashtag_counts(tag, public_posts)`: autocomplete becomes a prefix range over ~17,000 tags — 1.1 ms. The hard part is
not the table but the list of everything that changes a count, each in **the same transaction** as the change:

- a post is created, edited (its tags change), deleted;
- an author is deleted or restored — all of their tags move at once (a star: 4,000 posts). From lab 03 on, also an author
  who goes private or public: the references below already handle it.

Miss one and the counts drift for good; nothing in stage 1 shows it. Check them: recount with a query and compare (the references do
it after the tests: 0 mismatches).

How each DB keeps them:

- **PostgreSQL**: triggers. Statement-level with transition tables (`REFERENCING NEW TABLE AS changed`) — an import batch of 5,000
  posts updates each counter once, not 5,000 times. A trigger on `users` moves an author's tags when visibility changes.
- **MySQL**: in the application. A row deleted by `ON DELETE CASCADE` does **not** fire triggers in MySQL: deleting a post removes its
  `post_tags` rows and no trigger on `post_tags` sees it. Either no cascades, or counters in code.
- **MongoDB**: `$inc` in the same transaction as the post.
- PostgreSQL, MySQL: update counters **in tag order** — two transactions that touch the same tags in different
  orders deadlock. A trigger per `INSERT` locks them in the order of the text (`#b #a` vs `#a #b`): the reference
  locks all of a post's counters in tag order before writing its tags. MongoDB does not wait, so it does not
  deadlock — it aborts (below).
- **Who reads what.** A count is right only if the write that changes a post and the write that changes its author
  see each other. In PostgreSQL an edit locks the post, a privacy change locks the user: nothing makes them wait for
  each other, each trigger counts with the other's old state, and a tag goes to −1. The edit must also hold the
  author row (`FOR UPDATE OF p FOR SHARE OF u`). In MySQL under `REPEATABLE READ` a read after taking a lock still
  sees the snapshot of the first `SELECT` of the transaction — use locking reads or `READ COMMITTED`. In MongoDB a
  new post and its author going private write different documents, so both transactions commit (write skew): the
  post stays public and counted. Writing the author's document in the post's transaction makes them conflict.

**What writes pay.** 400 posts with the most popular tag, 4 writers at once:

| | without counters | with counters |
|---|---|---|
| PostgreSQL | 136 posts/s, p99 24 ms | 157 posts/s, p99 24 ms — the same, within noise |
| MySQL | 109 posts/s, p99 30 ms | 106 posts/s, p99 35 ms |
| MongoDB | 155 posts/s, p99 29 ms | **68 posts/s, p99 185 ms** |

PG and MySQL make the second writer **wait** for the row lock of the counter until the first commits — short
here, but it serialises every writer of one hot tag: at 1,000 posts per second under one tag, that row is the
limit. MongoDB **aborts** a transaction that
writes a document another open transaction wrote, and the driver runs it again: 765–785 aborted transactions for 400 posts
(two runs). The usual fix
is to split a hot counter: `{_id: "music#3", tag: "music", n}` with a random slot of 8, reads sum the slots — 123 aborts, 109 posts/s,
p99 72 ms. Other options: count asynchronously (then "counts are exact right after a post" is no longer true — the contract says it
is), or keep counters out of the transaction (a crash between the two loses a count).

## S3. Walk the index in the order of the answer

> **Lesson.** For "the newest N of X", make an index whose order is the answer, and stop after N rows.

A hashtag feed is "the newest 20 public posts with this tag". With only `(tag, post_id)` the planner chooses between two bad plans:
walk all posts newest first and check each for the tag (fast for a popular tag: 770 posts read for `music`), or read every link of the
tag and sort (fast for a rare one: 43 links). A tag with ~2,000 posts is bad for both: 47 ms in PG, and it grows with the history.

The fix is an index whose order **is** the answer: `(tag, created_at DESC, post_id DESC)`, with `created_at` copied into the link
table (a post's time never changes, so the copy never goes stale): 3.6 ms for the same tag — 21 index entries, then 21 posts.
The MySQL reference had this index since stage 1, and still read 415,000 rows (with the privacy condition of lab 03) — see S4.

- **AND of tags** (`tags=a,b`): walk the **rarest** tag's range and check the others with `EXISTS` (the counters say which is rarest).
- **OR of tags** (`tags_mode=any`): one index cannot return two ranges in one order. In SQL, one ordered walk per tag, each to
  `limit+1`, then `UNION` and cut again — two popular tags: 7 ms on an idle machine. MongoDB does it by itself: `tags: {$in:
  [a, b]}` sorted by time is a `SORT_MERGE` of two index scans, 22 keys read.

## S4. The optimizer needs statistics (MySQL)

> **Lesson.** A good index does not help if the optimizer expects the wrong number of rows. Give it statistics on skewed columns.

Without a histogram MySQL guesses how many rows a condition on an unindexed column keeps: 10%. In this lab the feed has one such
condition, `deleted_at IS NULL`, which really keeps 98% of the users. The guess is wrong, and the plan survives it: MySQL 8.4 still
walks `post_tags (tag, created_at, post_id)` and reads 21 rows.

One more condition breaks it. Lab 03 adds `AND NOT is_private`: two guesses multiply to 1%, about 500 users of 50,000. Now starting from
the users looks cheap, and MySQL reads every post of every author: 415,001 rows for the feed of `music`, 2.9 s. The references had this
column already when the lab 02 numbers were taken, so their stage 1 MySQL is slower here than yours may be. The fix:

```sql
ANALYZE TABLE users UPDATE HISTOGRAM ON deleted_at WITH 16 BUCKETS;               -- this lab
ANALYZE TABLE users UPDATE HISTOGRAM ON is_private, deleted_at WITH 16 BUCKETS;   -- from lab 03 on
```

With the histogram the estimate is 98%, and the same query starts from `post_tags`: 2 ms. By default (`MANUAL UPDATE`) histograms are not refreshed: after an import
and after big changes, refresh them (the reference does it in `POST /import/finish`) — or create them with
`UPDATE HISTOGRAM ... AUTO UPDATE` (8.4), and InnoDB's automatic statistics recalculation refreshes them too. PostgreSQL keeps such statistics by itself
(autovacuum's `ANALYZE`); run `ANALYZE` after a bulk load anyway — autovacuum gets there later.

## S5. Substring search

> **Lesson.** A B-tree finds prefixes, not substrings. Know which substring index your database has, and when the job belongs to a
> search engine.

`lower(text) LIKE '%the sea%'` cannot use a B-tree: 273 ms in PG, a full scan of 420,000 posts.

- **PostgreSQL**: `pg_trgm` and `CREATE INDEX ... USING gin (lower(text) gin_trgm_ops)`: 35 ms — 1,711 candidates by trigrams,
  52 after the recheck. Index: 65 MB for 195 MB of posts, built in 12 s.
- **MySQL** has no index for `LIKE '%…%'`. The closest is an ngram `FULLTEXT` index, queried with `MATCH ... AGAINST`
  (other semantics; use it as a prefilter and recheck with `LIKE`). `FULLTEXT ... WITH PARSER ngram` on these posts did not build: mysqld was killed for memory at the
  container's 1 GB. Without it MySQL walks posts newest first until 21 match: 5.2 s for a phrase in 52 posts.
- **MongoDB**: a `$regex` without an anchor reads everything too; `$text` is word-based (different semantics); `$search` is not in the 8.0 community server
  (from 8.2 it needs a separate `mongot` process).

What remains slow everywhere is a substring **plus** filters (`country`, `media`) sorted by time: a frequent word matches 30,000 posts
(7%), and the index cannot say which of them are from Germany. Several hundred milliseconds in PG, seconds in MySQL and MongoDB. That is
not an index problem but a search engine's job — lab 08 builds one.

## S6. Changing the schema of a live table

> **Lesson.** A schema change on a live table is a long transaction, a lock or a race with the writers, unless you split it up.

Moving to the stage 2 design on the snapshot took 20.5 s to copy `created_at` and `author_id` into 900,000 links (one `UPDATE`),
1–3 s per B-tree index, 12 s for the trigram index, 0.7 s to fill the counters. On a service that keeps working:

- one `UPDATE` of 900,000 rows is one long transaction — locks, a huge WAL burst, a replica falling behind. In production: batches of a
  few thousand by key, committed separately;
- in PostgreSQL `CREATE INDEX` blocks writes for the whole build; `CREATE INDEX CONCURRENTLY` does not, but scans the
  table twice, waits for open transactions, cannot run in a transaction and leaves an `INVALID` index if it fails.
  In MySQL adding a secondary index is online DDL and allows writes;
- the counters must start from a consistent number: a recount that overlaps live writes drifts (a post committed
  after the recount's snapshot is counted by its trigger, then overwritten — or the recount skips a tag the trigger
  already created). Install the triggers and recount in one transaction while writes to `post_tags` and `users` are
  blocked (`LOCK TABLE ... IN SHARE MODE`), or recount tag by tag under that counter's row lock. The reference only
  recounts at the import's finish and at its first start, when nothing writes.

## S7. Overload: the client gives up, the database does not

> **Lesson.** A client that gives up does not stop its query. Put the time limit and the concurrency limit on the server side too.

With the stage 1 MySQL reference at 40 rps, k6 gave up on requests after 10 s — and MySQL kept running them: 192 queries at once, for
nobody, the machine's load average at 105 on 2 cores. The service gets slower, the clients retry, the database does more useless work.
Put a limit on the server side too: `max_execution_time` (MySQL, for `SELECT`), `statement_timeout` (PG), `maxTimeMS` (Mongo) — and a
limit on the number of connections the service opens.

## S8. Left for you

- MySQL reads a post's tags with `WHERE post_id IN (...) ORDER BY pos` — 2,120 calls, 5 ms each. Which index makes it covering?
- `country` lives in users: search by country cannot use an index on posts. Copy it into posts? What does a user who moves cost then?
- The report shows 5–6 statements per HTTP request in PG (`BEGIN`/`COMMIT` included). How few can `GET /posts/{id}` make?
- Scale `m` (500,000 users, 4.2M posts): which of the fixes above stop being enough?

## Stage 2 interview questions

1. A count per hashtag is shown everywhere and must be exact right after a post. Where do you keep it, what changes it, and what
   happens with 1,000 posts per second under one viral tag — in PostgreSQL and in MongoDB?
2. Why can an index on `(tag, post_id)` give a feed that is fast for popular tags, fast for rare ones and slow for the middle?
3. The plan starts from the wrong table and reads 400,000 rows to return 21. How do you find out why, and what do you do in MySQL?
4. `WHERE tag IN ('a', 'b') ORDER BY created_at DESC LIMIT 20`: why can't one index range answer it, and what can?
5. You must add a column and backfill it on a table with 100M rows without downtime. Walk through it.
6. Clients time out after 10 s. Why can that make an overload worse, and what stops it?

---

## Appendix: the stage 2 numbers

**How the numbers below were taken.** Stage 1 against stage 2 versions of the author's reference implementations (they are not in the repository, to avoid spoilers), each from the same
snapshot, on the author's machine: 2 CPU, 3.8 GB, the DB container capped at 2 CPU / 1 GB, k6 at 0.5 CPU. Steps of 10, 20 and 40
requests per second, 30 s each, after a 20 s warm-up; the mix of `load/stage2.js` (feeds 46%, posts 20%, search 10%, autocomplete
10%, digest 4%, stats 3%, new posts 7%). They are for comparing runs on one machine, not absolute. "p99 at 40" is the 99th percentile
latency at 40 requests per second.

| | stage 1 at 40 rps | stage 2 at 40 rps |
|---|---|---|
| PostgreSQL | p99 3.8 s, 80 requests dropped (all 50 k6 virtual users were busy waiting) | p99 106 ms, nothing dropped |
| MySQL | 97.6% errors (and 26% already at 10 rps) | p99 146 ms, 0.1% errors |
| MongoDB | p99 5.6 s, 65 dropped | p99 382 ms, nothing dropped |

By action, p99 at 40 rps, stage 1 → stage 2:

| action | PostgreSQL | MySQL | MongoDB |
|---|---|---|---|
| autocomplete | 3778 → 5 ms | timeout → 9 ms | 8710 → 39 ms |
| digest | 2779 → 20 ms | timeout → 41 ms | 4520 → 78 ms |
| hashtag feed | 1966 → 8 ms | 97.7% errors → 38 ms | 1802 → 62 ms |
| search | 7450 → 140 ms | timeout → 3253 ms | 5174 → 5203 ms |

MySQL's stage 1 latencies are mostly of failed requests (97.6% errors at 40 rps, most of them fast) — compare its errors,
not its milliseconds. Part of them comes from the `is_private` condition of lab 03, which the references already had (S4).

These runs were made before the polygon's MySQL got `temptable_max_ram = 128M` and `MALLOC_ARENA_MAX=2` (lab 04), so your
MySQL is set up slightly differently.
