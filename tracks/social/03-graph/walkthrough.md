# 03 — Walkthrough: follows, private accounts, blocks

> Status: the tests pass on reference implementations for PostgreSQL 17, MySQL 8.4 and MongoDB 8.0 (and the
> lab 01–02 tests stay green on them), and catch the typical mistakes (checked by breaking the references on
> purpose: 18 mistakes, all caught). The DB-specific claims marked ✔ were checked live (2026-12-10).
> Waiting for the author's review.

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

Hashtag counters count public authors only, whoever asks. A counter that depends on the viewer cannot be
cached and leaks information: "the tag has 5 posts, I see 3" tells you someone private uses it.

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
