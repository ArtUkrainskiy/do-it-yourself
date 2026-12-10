# 02 — Posts and hashtags: walkthrough

> Read this **after** the tests pass (or when you are well and truly stuck).
> Status: the tests pass on reference implementations for PostgreSQL 17, MySQL 8.4 and MongoDB 8.0, and
> catch the typical mistakes (checked by breaking the references on purpose). The DB-specific claims marked ✔
> were checked live on those versions (2026-12-10). Still waiting for the author's review.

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
