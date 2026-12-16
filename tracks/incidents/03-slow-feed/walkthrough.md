# 03 — The feed is slow since Monday: walkthrough

> ✔ — checked live on the service you were given (2 cores). Your numbers differ, the proportions should not.

## The cause in one paragraph

Release 1.14 brought three independent problems. The number of likes is counted through an index that does not fit, 20 times per page. The `OR` for your own posts has left the planner one
plan, which is excellent for active readers and reads the whole table for the others. And every request looks up its user by `lower(username)`, for which there is no index. Each of them hides the
next one. Muting, the suspect, is innocent.

On staging none of this shows: with a few hundred rows every plan is fast.

## 1. What it looks like

✔ `./poly reproduce`, one feed and one profile a second:

| median | original | + likes index | + feed query | + index on `lower(username)` |
|---|---|---|---|---|
| follows 50 | 1286 ms | 118 ms | 123 ms | 15 ms |
| follows 3,000 | 957 ms | 118 ms | 148 ms | 39 ms |
| follows 3 silent authors | 1533 ms | **667 ms** | 113 ms | 11 ms |
| follows nobody | 947 ms | **593 ms** | 104 ms | 4 ms |
| a profile | 135 ms | 110 ms | 114 ms | 3 ms |

Read the second column again. A developer who tests with their own account (follows 50) sees 1.3 s become 0.1 s and closes the ticket. Newcomers, the people who
decide today whether to stay, still wait more than half a second for an empty page.

## 2. The evidence

✔ `pg_stat_statements` after the first `reproduce`:

```
 calls | mean_ms | total_ms | query
   495 |    47.2 |    23373 | SELECT count(*) AS n FROM likes WHERE post_id = $1
    35 |   300.4 |    10515 | SELECT p.id, … FROM posts p WHERE (p.author_id IN … OR …
    66 |   135.0 |     8912 | SELECT … FROM users WHERE lower(username) = lower($1)
```

Three lines, three causes, before reading any code. Sort by the **total**: by the mean the likes would be last, and a log of "slow queries over 200 ms" does not contain them at all.

**Is it muting?** The plan answers: `Index Only Scan using mutes_pkey … rows=0 loops=21`, 0.001 ms each: it runs for the posts that are left, not for all. The experiment agrees: ✔ without that condition `user_10001` still
waits 0.65 s. A suspect is cleared by a measurement, and that takes two minutes; taking the feature out takes a release, and changes nothing.

## 3. Likes: the order of columns

The primary key is `(user_id, post_id)`. It answers "what does this person like" and "does this person like this post". For "who likes this post" the first column is missing, so the table is
read: ✔ `Parallel Seq Scan on likes`, 33 ms; with the index 0.07 ms.

```sql
CREATE INDEX likes_by_post ON likes (post_id);
```

In 1.12 nobody asked that question. A new question to an old table is the moment to look at `EXPLAIN` — on data of the real size.

## 4. The feed: one plan for everybody

✔ After the first repair, the same query and the same plan for two readers:

| | rows removed by the filter | time |
|---|---|---|
| follows 50 | 1,863 | 8 ms |
| follows three silent authors | 800,985 | 520 ms |

"Walk through the posts from the newest, keep those of my authors, stop at 21." The planner likes it: it assumes that the matching posts are spread evenly, so it will stop soon. For the silent authors that assumption is wrong,
and for a newcomer there is nothing to stop at.

**Repairs that do not help or are not enough**

- `author_id IN (SELECT target_id … UNION ALL SELECT me)` instead of the `OR`. It looks like the textbook answer. ✔ 1036 ms for `user_6001`: still the same walk.
- Dropping `posts_by_time`, so that the planner has to use the other index. ✔ It does not: because of the `OR` it reads the whole table, for every reader, with three processes at
  once. About 90 ms for the silent ones, 264 ms for 3,000 authors, and no processor left for anybody else.
- "Only the last 30 days". Fast, and ✔ the silent authors' readers get an empty feed. That is a product decision, not a repair.
- A cache for a minute. The second request is fast; ✔ your own new post is missing.

**What does: start from the authors**

```sql
SELECT p.* FROM authors f CROSS JOIN LATERAL (
    SELECT … FROM posts WHERE author_id = f.a AND (created_at, id) < (cursor)
    ORDER BY created_at DESC, id DESC LIMIT 21) p
ORDER BY p.created_at DESC, p.id DESC LIMIT 21;
```

`authors` = the followed ones and yourself, without the muted ones. ✔ 0.3 ms for three authors, 1.6 ms for 50, about 50 ms for 3,000 (with a cold cache ten times that). It passes the checks. The work now grows with the number of
authors instead of the number of posts.

**Better for the many:** at most 21 authors can be on the page: those whose latest post is the newest. Find them first, with `LIMIT 1` per author, then take 21 posts from these only:

```sql
WITH authors AS (
    SELECT a FROM (SELECT target_id AS a FROM follows WHERE follower_id = $me UNION SELECT $me) x
    WHERE NOT EXISTS (SELECT 1 FROM mutes m WHERE m.user_id = $me AND m.muted_id = x.a)
), heads AS (
    SELECT f.a FROM authors f CROSS JOIN LATERAL (
        SELECT created_at, id FROM posts WHERE author_id = f.a AND (created_at, id) < (cursor)
        ORDER BY created_at DESC, id DESC LIMIT 1) h
    ORDER BY h.created_at DESC, h.id DESC LIMIT 21
)
SELECT p.* FROM heads f CROSS JOIN LATERAL ( … as above … ) p ORDER BY p.created_at DESC, p.id DESC LIMIT 21;
```

✔ About 21 ms for 3,000 authors, the same as before for the others.

**Also right:** ask how many authors the reader follows and choose one of two queries in the code (✔ passes). The limit is a number that somebody has to look after.

When even this is too slow, the feed is written in advance, for every reader: see [the feed lab](../../social/05-feed/) of the social network.

## 5. The username: fast enough to be missed

✔ With the first two repaired, every reader gets their feed in 100–150 ms, steps 1–3 are green — and at 40 feeds and 20 profiles a second the **median is 2 s**. Two thirds of the requests
could not even be sent.

The arithmetic could have told: the lookup takes about 100 ms under way and keeps two processes busy (`Workers Launched: 1`, and the leader). 60 a second need several times more processor time than two cores have. Above 100% there is no "a bit slower": the queue
grows as long as people come. Latency of one request says little about capacity; **calls × cost** does.

```sql
CREATE UNIQUE INDEX users_by_lower ON users (lower(username));
```

An index on `username` does not help a condition on `lower(username)`: it is sorted by something else. And it has to be `UNIQUE`: since 1.14 `Anna` and `anna` are one person, but the service only looks before it inserts, and two registrations at the same time
both find nothing (incident 02 is about that). The old `UNIQUE (username)` would let them both in.

The check sees this in two ways. The load of step 4 depends on your machine: a fast one may carry it even without the index. The pages do not: an empty
feed reads about 2,800 pages without the index and a dozen with it (✔), and the limit is 1,000.

## 6. Before you do it in production

- `CREATE INDEX` blocks writes to the table while it runs: ✔ 0.3 and 0.9 s here, minutes on a big table. `CREATE INDEX CONCURRENTLY` does not, but it cannot run in a transaction, and our `migrate()` opens one; when it fails, it leaves an invalid index behind that you have
  to drop.
- The unique index fails if `Anna` and `anna` exist already. Look first: `SELECT lower(username) FROM users GROUP BY 1 HAVING count(*) > 1`. What do you do with the second one?
- The order: the likes index first. It needs no release and takes away most of the pain; then there is time to think about the query.

## 7. Left for you

- `show()` still runs three statements per post: ✔ 495 × 3 calls for 35 feeds. At 0.1 ms each, with the database next door, nobody notices. How long does a page take when the network adds 1 ms to every statement? Rewrite it to a constant number of statements.
- A post with a million likes: what does `count(*)` cost then, with the index?
- Which check in your CI would have stopped 1.14? What data does it need?

## Interview questions

1. Everything became slow after a release. What do you look at, in which order, and what do you do in the first ten minutes?
2. Why sort by total time and not by the slowest query? When is the mean misleading?
3. There is an index on `(user_id, post_id)`. Which queries can use it, and which cannot?
4. `WHERE author_id IN (…) ORDER BY created_at DESC LIMIT 20`: which two plans are possible, and for which data is each of them bad?
5. The same query is fast for one user and slow for another. Name three possible reasons, and how you would tell them apart.
6. What is N+1, when does it hurt, and why may it be invisible on your laptop?
7. A request takes 100 ms when it is alone. How many a second can the service take? What else do you need to know?
8. How do you add an index to a table that is being written to? What can go wrong?
