# 02 — The numbers do not add up: walkthrough

> ✔ — checked live on the service you were given.

## The cause in one paragraph

`find()` reads the whole post, Python adds one, `UPDATE posts SET like_count = %s` writes the result as a constant. Two requests that read the same 10 both
write 11: one like is lost. A transaction does not help: at `READ COMMITTED` nothing stops another transaction from changing a row that you have only read. The read and the
write are twenty lines apart, in two functions; that is why nobody saw it.

## 1. What it looks like

✔ `./poly reproduce` with the original service, 625 requests in 20 s, none of them with an error:

```
          like_count  likes listed   people    comment_count  comments listed
post 1            21            94       91               14               60
post 2            19            75       71               20               75
post 3            20            86       81                9               35
```

Three quarters of the likes of a popular post are lost. And there are more likes than people: the second bug.

Nothing in the logs, nothing slow, all tests green. Bugs like this are found by comparing data with data. A query like this one is worth running
every night, before a user does it for you:

```sql
SELECT count(*) FROM posts p WHERE like_count <> (SELECT count(*) FROM likes l WHERE l.post_id = p.id);   -- ✔ 139 of 5,000
```

## 2. Lost updates: four right repairs

| Repair | How | Remember |
|---|---|---|
| A relative update ✔ | `SET like_count = like_count + 1 … RETURNING like_count` | the first choice: one statement, no extra round trip |
| A lock first ✔ | `SELECT … FOR UPDATE` on the post, **before anything else**, then read–compute–write as before | for when the new value needs real logic in the code |
| Optimistic ✔ | `REPEATABLE READ`, and on `SerializationFailure` the **whole** request again | without the retry: ✔ 19 of the requests of the crowd got a 500 |
| No counter ✔ | `SELECT count(*)` when reading | always right. The price comes with volume: lab 04 of the social network has the measurements |

All of them make likes of **one** post wait for each other, except the last one. For a post that gets hundreds of likes a second see the same lab 04 (the hot
row).

## 3. Repairs that look right

**A lock in the process** (`threading.Lock`). Works on your laptop, works in every test against one process. ✔ Here, with two copies:
`like_count` 53, people 81.

**A recount instead of an increment**, in the transaction of the like:

```sql
INSERT INTO likes …;
UPDATE posts SET like_count = (SELECT count(*) FROM likes WHERE post_id = posts.id) WHERE id = …;
```

It looks bulletproof. ✔ It still loses likes: A and B insert, both start the `UPDATE`, B waits for A's lock on the row. When A commits, B goes on with the new version
of the **row**, but the subquery still uses the snapshot from the start of the statement, in which A's like was not committed. The next like repairs the number, so you see it only
when it was the last one: our check catches it in about two runs of three. (Lock the post in one statement and count in the next one, and it is right.)

**A lock that comes too late.** `INSERT INTO likes`, then `SELECT … FROM posts … FOR UPDATE`, then the update. ✔ `DeadlockDetected`, 16 requests of the crowd got a
500. The insert has a foreign key to `posts`, and checking it takes a `KEY SHARE` lock on the post's row. Two likes both hold it, both want `FOR UPDATE`, each waits for the other. Lock
first — or ask for `FOR NO KEY UPDATE`, which does not conflict with foreign keys. (A plain `UPDATE` of `like_count` takes exactly that one, so the relative update has no such problem.)

## 4. Once per person

`has_liked()` and then `INSERT` is the same race with rows: *check, then act*. No isolation level below `SERIALIZABLE` and no `FOR UPDATE` helps directly: **there is no row yet to
lock**. (Locking the post does: it makes all likes of the post wait.)

The tool is a constraint, and the answer comes from the same statement:

```sql
INSERT INTO likes (post_id, user_id) VALUES (…) ON CONFLICT DO NOTHING RETURNING id;
```

A row → you are the one who liked: count it, 201. No row → 200, do not count. The second request waits until the first one commits, so it is never wrong.

- The constraint without `ON CONFLICT`: ✔ `UniqueViolation`, a 500 for the second tap. The data is right, the user sees an error.
- Relative updates without the constraint: the numbers match the *rows*, but a person can be there twice, and their unlike removes both rows and subtracts one.
- Deletions need the same care. 16 requests delete one comment: all of them find it, one deletes it. ✔ With a relative update alone the post went from 2 comments to 0, with one still in the list. Subtract only if your `DELETE … RETURNING` has returned a row.

## 5. The old data

```sql
-- 1. the first like of a person stays
DELETE FROM likes l USING likes first
WHERE first.post_id = l.post_id AND first.user_id = l.user_id AND first.id < l.id;

-- 2. from now on the database makes sure
DROP INDEX likes_by_post;
ALTER TABLE likes ADD CONSTRAINT likes_once UNIQUE (post_id, user_id);

-- 3. the numbers of the posts, counted from the lists; only the wrong ones are written
UPDATE posts p SET like_count = x.likes, comment_count = x.comments
FROM (SELECT p.id, (SELECT count(*) FROM likes WHERE post_id = p.id) AS likes,
                   (SELECT count(*) FROM comments WHERE post_id = p.id) AS comments FROM posts p) x
WHERE x.id = p.id AND (p.like_count, p.comment_count) IS DISTINCT FROM (x.likes, x.comments);

-- 4. then the authors
UPDATE users u SET likes_received = x.n
FROM (SELECT u.id, coalesce(sum(p.like_count), 0) AS n FROM users u LEFT JOIN posts p ON p.author_id = u.id GROUP BY u.id) x
WHERE x.id = u.id AND u.likes_received <> x.n;
```

**Code first, data second.** The developer in May corrected the data only. And "code first" means *all* copies: during a rolling deploy the old copy is still running, reads 10, and writes its 11 over your
corrected 57. Our runner stops both copies before it starts the new ones and migrates before the service listens, so one release is enough here and the checks cannot see the difference. Your production does not stop.

**On a live service the order has a hole in it.** The final code needs the constraint; the constraint needs data without duplicates; the data stays clean only under repaired code. And `ON CONFLICT DO NOTHING` **without
the unique index is no protection at all**: there is nothing to conflict with, so both inserts succeed ✔, silently. (Name the target, `ON CONFLICT (post_id, user_id) DO NOTHING`, and PostgreSQL
refuses to run it without the index ✔. Better an error in the first minute than duplicates for a week.) So there is a release in between, whose code is right on the **old** schema:

| | What | Why it is safe |
|---|---|---|
| 1 | Release A: every like, unlike, comment and deletion first locks the post, `SELECT … FROM posts WHERE id = … FOR NO KEY UPDATE`, and **in the next statement** looks whether the like is there; then inserts or deletes, then changes the counters relatively | the lock makes "check, then act" right without a constraint, at `READ COMMITTED`. The price: all likes of one post wait for each other, for a few days |
| 2 | Wait until the **last** old copy is gone | an old copy ignores the lock and writes constants. Until then the data still goes wrong, and repairing it is useless |
| 3 | Delete the duplicates, then `CREATE UNIQUE INDEX CONCURRENTLY`, then `ADD CONSTRAINT … UNIQUE USING INDEX` | release A makes no new duplicates. If the index fails, somebody still does: drop the `INVALID` index and look for them |
| 4 | Recount, post by post | see below |
| 5 | Release B: `INSERT … ON CONFLICT (post_id, user_id) DO NOTHING RETURNING id`, **still with the lock** | the constraint is there, and A and B queue at the same lock |

**You can stop here.** B is right, and likes of one post wait for each other in the final code too (they all update its row). What the lock costs is a round trip and a longer wait at a hot
post. Measure before you remove it.

**If you do remove it, the next release is not just B without the lock.** B locks the post, then the like; the code from section 2 (call it D) inserts the like, then updates the post. For two taps of *one* person:

| | B | D |
|---|---|---|
| 1 | | `INSERT INTO likes` |
| 2 | `SELECT … FROM posts … FOR NO KEY UPDATE` | |
| 3 | `INSERT … ON CONFLICT DO NOTHING`: waits until D commits | |
| 4 | | `UPDATE posts`: waits until B commits ✔ `deadlock detected` |

The constraint does not help, and neither does `FOR UPDATE` in B. The data stays right (one of the two is rolled back), the service does not: PostgreSQL looks for deadlocks only after `deadlock_timeout`, a
second, and everybody else at that post waits behind the two. ✔ Three people who like and unlike one post in 8 connections, 12 s of `pgbench`: B with B 16,770 transactions, B with D **66**.
Measure it yourself: `tracks/incidents/02-wrong-counters/rollout/measure.sh` (PostgreSQL has to run; it works in a database of its own and removes it).

To change the order of two locks while both versions run, first give them a lock that both take **before** those two:

| | What | Who runs side by side, and why that is safe |
|---|---|---|
| 6 | Release C1: `pg_advisory_xact_lock` on (post, user), then the lock of the post, then as B | B and C1: both lock the post before the like |
| 7 | Release C2: the same advisory lock, then as D | C1 and C2: the order differs, but two taps of one person already queue at the advisory lock, and different people meet only at the post |
| 8 | Release D: without the advisory lock | C2 and D: both insert the like before they touch the post |

Each step starts when the **last** copy of the release before the previous one is gone. ✔ The same `pgbench` at every step: no deadlock. Deleting a comment has the same two orders (the comment, the
post) and needs the same care.

Details of steps 3 and 4:

- a plain `ADD CONSTRAINT … UNIQUE` blocks all writes to `likes` while it builds the index: hence `CONCURRENTLY` (which does not run inside a transaction: your migration tool has to know that);
- the recount above counts with the snapshot of its start and overwrites likes that arrive meanwhile: you would be making the same bug as a migration. Post by post: lock the row, count **in the next statement**, write, commit. In batches, with pauses.

## 6. Left for you

- Product pays by `likes_received`. Would you pay by a counter, or count the likes once a month from the table? What would you show an author who disputes the sum?
- Which of your own services has "read, change in the code, save the whole object"? (An ORM does exactly that by default: `post.like_count += 1; post.save()`. Look for `F()` in Django, `update_all` /
  `increment_counter` in Rails, `@Version` in JPA.)
- The unlike and the like of one person cross each other on the way. Which one should win? Can the server know?

## Interview questions

1. Two transactions read a row, add one, and write it. Which isolation levels of PostgreSQL lose an update, and what happens at the others? And in MySQL at its default `REPEATABLE READ`?
2. Does `SELECT … FOR UPDATE` solve it? What if one of the writers forgets it?
3. Optimistic or pessimistic locking: when which? What does a retry need from the code it repeats?
4. How do you guarantee "at most one row per user and post" when two requests come together? Why is "SELECT, then INSERT" not enough even in a transaction?
5. `UPDATE … SET n = (SELECT count(*) …)` in every transaction: why can the number still be wrong?
6. An `INSERT` with a foreign key and a `SELECT … FOR UPDATE` of the parent deadlock. Explain it and name two ways out.
7. The counters in production are wrong. In which order do you repair the code and the data, and what about the minutes in between?
8. How would you add a unique constraint to a table with 500 million rows and some duplicates, without stopping the service?
