# 01 — Profiles and registration: walkthrough

> Read this **after** the tests pass (or when you are well and truly stuck).
> ✔ marks a claim about a database that was checked live on PostgreSQL 17, MySQL 8.4 and MongoDB 8.0.

Below are the decisions this lab makes you take, and the traps the tests check.
Each section has a **Postgres / MySQL / Mongo** subsection: the same problem is solved differently.

---

## 1. Case-insensitive uniqueness

The test registers `Alice_x`, then `alice_x` → 409. Then it expects `GET /users/ALICE_x` to work
and return `Alice_x`.

**The wrong way:** `SELECT ... WHERE lower(username)=...` before an `INSERT`, without a constraint in the DB.
Two parallel registrations both pass the check (the last step of the lab, `race`, does exactly this).
**Uniqueness can only be guaranteed by the DB itself**; the check in code is only for a nice error message.

- **Postgres.** Options: a unique index on `lower(username)`; a `citext` column; a nondeterministic
  ICU collation. The catch with the last one: `LIKE` does not work on columns with a nondeterministic
  collation before PG 18, and prefix search needs exactly that. The simplest and most transparent is an index on `lower()`.
- **MySQL.** ✔ The default collation `utf8mb4_0900_ai_ci` is already case-insensitive, and also
  **accent-insensitive**: `josé@x.com` and `jose@x.com` are one value for a UNIQUE index. Username is
  ASCII-only, but email is not. Decide whether that is what you want, or whether you need `_as_ci` / `utf8mb4_bin` on a normalised column.
- **Mongo.** Either a unique index with `collation: {locale: "en", strength: 2}` (and then queries must
  specify the same collation), or store a separate field `username_lc` with a unique index on it.
  The second is more predictable. ✔ A query **without** the collation is worse than slow: it does a full scan
  **and compares case-sensitively** — `find({username: "USER5"})` returned 0 documents, with the collation 1.
  A third way removes that trap: create the collection with a default `collation`; its indexes and queries
  inherit it.

## 2. Soft delete and uniqueness

A deleted user frees its username, but its row stays (for restore). So **uniqueness must apply
to active rows only**.

- **Postgres:** a partial index `UNIQUE (lower(username)) WHERE deleted_at IS NULL`.
- **MySQL:** there are no partial indexes. ✔ A classic trick: a generated column
  `username_active = IF(deleted_at IS NULL, lower(username), NULL)` with UNIQUE on it.
  NULLs do not conflict with each other. Variants: a functional index on the same expression (8.0.13+).
- **Mongo:** a partial index with `partialFilterExpression`. ✔ `$exists: false` and `$ne` are rejected in the
  filter, but `{deleted_at: null}` (equality with null) is accepted in 8.0 and works: documents without the
  field or with `null` are in the index, deleted ones are not.

The restore test checks the reverse: while the account was deleted, the username was taken → 409, **and nothing
was changed**. The tests want **every** taken field in `fields`, and a unique-violation error names only the
first index it hit. So check both fields before writing to fill `fields`; the constraint stays as the backstop for
races, and its error must map to the right field.

## 3. Interests "in use" — including deleted users

`DELETE /interests/{slug}` → 409 even when the only user has been deleted (it can still be restored).

- **Postgres / MySQL:** ✔ a foreign key with `ON DELETE RESTRICT` does this, because the soft-deleted row is still
  in the table — for longer than the contract asks: after 30 days the user cannot be restored, and the interest must be
  deletable again. Something has to remove the links of expired users: a daily job, or a delete of those links just before
  the interest is deleted. The tests cannot wait 30 days, so they do not see this. Catch the FK error and turn it into 409 `in_use`. Or check before deleting, but then
  remember the race.
- **Mongo:** there are no foreign keys. You have to check `users.countDocuments({interests: slug}, {limit: 1})`
  yourself, and **between the check and the delete someone can register with that interest**. Either accept
  that (and say so out loud in the interview), or make the two writes collide. A transaction alone does not help:
  they touch different documents (write skew). With a counter on the interest — registration increments it,
  delete requires it to be 0, both in transactions — the two hit the same document and one of them fails.

## 4. The interest tree

Requirements: path to the root, subtree (for search), moving a subtree, depth ≤ 3, no cycles.

| Model | Path to root | Subtree | Move | Notes |
|---|---|---|---|---|
| Adjacency list (`parent`) | recursive CTE | recursive CTE | 1 UPDATE | simple; recursion on every read |
| Materialized path (`/art/photo/street`) | for free | `LIKE '/art/%'` | UPDATE of all descendants | fast reads, renaming a slug is expensive |
| Closure table (ancestor, descendant, depth) | JOIN | JOIN | delete and insert links | universal, more writes |
| Nested sets | range | range | recompute half the tree | hardly ever chosen today |

At depth ≤ 3 and hundreds of nodes, any of them works. The point of the lab is to **say out loud which one
and why**, and not to break the move: the test moves a subtree and checks the `path` of a **descendant**.

- **Postgres:** `WITH RECURSIVE`; since PG 14 there is a `CYCLE` clause, a safety net against infinite recursion.
- **MySQL:** `WITH RECURSIVE` (8.0+); ✔ infinite recursion is cut off by `cte_max_recursion_depth`
  (1000 by default) with an error, not a hang.
- **Mongo:** `parent` + an `ancestors: [...]` array with a multikey index (the subtree is one query
  `{ancestors: "art"}`), or `$graphLookup` with `maxDepth`.

**The cycle trap.** The test asks to make a root leaf its own parent. The depth check does not save you
(1 + 1 = 2 ≤ 3). Without an explicit cycle check the row ends up with `parent = slug`, and the next
recursive query **never ends**. In the reference implementation this hung the endpoint, and the query kept
eating CPU in the DB after the HTTP timeout. Remember this when someone tells you "recursion is a safe default".

## 5. The order of languages

`languages: ["fr", "en", "de"]` must come back in exactly that order. A bare M:N table
`(user_id, code)` has no order: you get either "sorted by code" or "whatever happens".

- **SQL:** a `position` column in the link table; `ORDER BY position`.
- **Mongo:** an array inside the document keeps order by nature. This is the case where the document model
  is genuinely simpler.

## 6. Search: interest subtree + newest first + pagination

```
GET /users?interest=art&country=DE&limit=20&cursor=...
```

1. Expand the subtree into a list of slugs (the tree is small, it can be cached).
2. Find users with at least one of these interests: `EXISTS` / semi-join, not `JOIN` + `DISTINCT`
   (a user with two matching interests must not show up twice — the test has one).
3. Sort by `(created_at DESC, id DESC)` and cut by the cursor.

At stage 1 this is about correctness. At stage 2, with 1M users, the classic problem shows up: **the filter is in the link
table, the sort is in the main table**, and one index cannot cover both. Think in advance about what you will do: denormalise
`created_at` into `user_interests`, a different query shape, or both.

## 7. LIKE and prefix search

`q=s123_` must not find `s123x_extra`. In `LIKE`, `_` means "any character" and `%` means "anything".
Escape them (and the escape character itself).

- **Postgres:** ✔ for `lower(username) LIKE 'abc%'` to use an index, you need an index on `lower(username)`
  **with `text_pattern_ops`** (if the DB collation is not `C`). A plain btree on `lower()` will not
  help a LIKE.
- **MySQL:** a prefix `LIKE 'abc%'` uses a normal index; the default escape character is `\`.
- **Mongo:** `/^abc/i` cannot use an index efficiently (case-insensitivity breaks the bounds),
  `/^abc/` on a `username_lc` field can. ✔ On 5000 documents: `/^user12/` examined 112 index keys,
  `/^user12/i` — all 5000. Do not forget `escapeRegExp`, since q is user input: the test sends `q=<prefix>.`,
  and an unescaped `.` matches any character.

## 8. The cursor and timestamp precision

The test inserts a new user between pages and checks that the second page did not "shift". OFFSET
cannot do that; a keyset by `(created_at, id)` can.

Traps:
- **MySQL:** `DATETIME`/`TIMESTAMP` have **one-second** precision by default. Several registrations per second
  → equal `created_at`, and the order is decided only by `id`, and if that is a UUIDv4 it is random. You need `DATETIME(6)`.
  ✔ Worse, extra digits are **rounded, not dropped**: `10:00:00.700` is stored as `10:00:01`, so
  `23:59:59.7` lands on the next day.
  ✔ A row comparison `(a, b) < (?, ?)` is not turned into a range in 8.4: the plan reads the index from the
  start and filters. On a deep page of 50,000 rows it read 48,580 index entries; the expanded form
  `a < ? OR (a = ? AND b < ?)` read 20. Page one looks fine either way — check deep pages.
- **Postgres:** `now()` returns the same value for the whole transaction. If you create several rows
  in one transaction, use `clock_timestamp()`.
- **Anywhere:** if the cursor is built from `created_at` **rounded to milliseconds** (as in JSON), and the DB stores
  microseconds, rows in the same millisecond get lost or duplicated at the page boundary. Put the full value
  into the cursor, or don't compare by time at all.
- An invalid cursor → 422, not 500. The cursor is input from outside: decode it defensively.

## 9. Atomicity of failed requests

`PATCH {display_name: "...", languages: ["xx"]}` → 422, and `display_name` **did not change**. The same for
registration: a 422 on interests must not leave a user without interests behind.
Validate before writing, and do everything in one transaction (in Mongo, either a transaction or
validation of all references before writing to a single document).

## 10. Smaller things the tests look at

- `PUT` is a full replace: a field missing from the body is reset (`phone_code` → null).
- Changing only the case of your own username (`dora` → `Dora`) is not a conflict with yourself.
- The password is not returned anywhere; storing it — slow hash only (bcrypt / scrypt / argon2).
  bcrypt takes **72 bytes** (not characters!), and 72 Cyrillic characters is 144 bytes. Some libraries cut the rest off
  silently, others raise an error — a 500 if you do not expect it. Hash the password with SHA-256 first (base64, not raw
  bytes), or use argon2.
- 13 years "as of today in UTC": the contract settles February 29 (born 29 Feb → 13 on 1 March in a common year);
  the user's own time zone is still an edge case worth raising in a review.

---

## Interview questions on this lab

1. How do you make email case-insensitive unique? Why is "SELECT, then INSERT" not enough?
2. Soft delete and a unique index: how is it done in PG, MySQL, Mongo?
3. Four ways to store a tree in a relational DB. Which one would you choose when the tree is read often and moved rarely? And the other way round?
4. Why is OFFSET pagination bad? How does keyset work, and what does it require from the index?
5. Why does `LIKE 'abc%'` not use an index in Postgres even though there is an index on the column?
6. UUIDv4 as a primary key in InnoDB: what goes wrong? What about UUIDv7 or bigint?
7. A FK with `ON DELETE RESTRICT` versus a check in code: what does each guarantee under concurrent load?
8. Where is the document model genuinely simpler than the relational one in this lab, and where is it harder?
9. What is write skew? Show where it can happen in this lab (hint: deleting an interest vs. registration in Mongo).
10. Why is bcrypt deliberately slow, and how does that affect the capacity of a registration endpoint?
