# 04 — A migration stopped the service: walkthrough

> ✔ — checked live on the service you were given.

## The cause in one paragraph

The report has read `posts` and keeps its transaction open: it holds the weakest lock there is, `ACCESS SHARE`. `ALTER TABLE` needs `ACCESS EXCLUSIVE` and waits for it. Every
`SELECT` that comes later conflicts with the *waiting* `ALTER` and stands behind it. Ten of them, and the connection pool of 2.3 is empty. Nobody does anything, so the CPU is idle. Three more mistakes
wait behind the first one: everything runs in one transaction, one `UPDATE` touches all posts, and the new schema rejects what the old version writes.

## 1. What it looks like

✔ `./poly reproduce` with the original release:

```
                 reads    median   slowest  failed      writes    median   slowest  failed   version
  0- 5 s            42      4 ms      9 ms       0          18      4 ms     10 ms       0   2.3
  5-10 s            32      3 ms  10001 ms      10          28      3 ms  10001 ms       5   2.3
 10-15 s            26  10000 ms  10001 ms      26          19  10000 ms  10001 ms      19   2.3
 15-20 s             9  10000 ms  10005 ms       9           4  10000 ms  10001 ms       4   2.3
 20-25 s            30  10000 ms  10003 ms      28          17  10000 ms  10001 ms      12   2.3
 25-30 s             9   3835 ms   4284 ms       0           3   4063 ms   4239 ms       1   2.3
 30-35 s            33   1222 ms   3250 ms       0          27    565 ms   3341 ms       3   2.3 and 2.4
 35-40 s            32      2 ms    209 ms       0          28      4 ms      5 ms       0   2.3 and 2.4
 40-45 s            28      2 ms      4 ms       0          32      3 ms      5 ms       4   2.3 and 2.4
```

The report ends at 25 s, but people wait until 30: that is the `UPDATE`. Then everything is fast, and publishing still fails now and then: those who come to 2.3.

✔ The database at that moment:

```
 pid  |    app    |        state        |       waits       | blocked_by | query
 4200 | analytics | idle in transaction | Client:ClientRead | {}         | SELECT count(*) FROM posts;
 4220 | kadr      | active              | Lock:relation     | {4200}     | ALTER TABLE posts ADD COLUMN …
 4174 | kadr      | active              | Lock:relation     | {4220}     | SELECT p.id, u.username AS author …
 …      ten of these: the whole pool of 2.3
```

On the dashboard: *Sessions: what the active ones wait for* jumps to 11 × `Lock: relation`, *The oldest transaction* grows in a straight line, and *Locks* shows one `accessexclusivelock`.

## 2. 11:06, you are on call

Three things can be stopped.

| | What happens |
|---|---|
| The container of 2.4 | ✔ **nothing gets better.** PostgreSQL does not notice that the client has gone while the session waits for a lock: the `ALTER` stays in the queue, and everybody behind it. (`client_connection_check_interval` changes that; it is off by default) |
| The report | people can work again — after the `UPDATE`. And somebody else has lost their work because of your release |
| The session of the migration | ✔ the queue is empty at once, a read takes 3 ms again |

```sql
-- In psql connected to incident_04, inspect the waiting statements and identify the migration.
SELECT pid, query_start, query FROM pg_stat_activity
WHERE datname = 'incident_04' AND wait_event_type = 'Lock' AND pid <> pg_backend_pid();
\prompt 'Verified migration PID: ' migration_pid
SELECT pg_terminate_backend(pid) FROM pg_stat_activity
WHERE datname = 'incident_04' AND pid = :'migration_pid'::int AND pid <> pg_backend_pid()
  AND wait_event_type = 'Lock' AND query ILIKE '%ALTER TABLE%';
```

First the container, then its session: an orchestrator starts the container again, and the next `ALTER` takes its place in the queue.

## 3. The release, repaired

✔ The whole way, four files instead of one:

```sql
-- 003_last_activity.sql
ALTER TABLE posts ADD COLUMN last_activity_at timestamptz;           -- the old rows stay NULL: that is how we find them

-- 004_comments_of_2_3.sql
CREATE FUNCTION post_is_active() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    UPDATE posts SET last_activity_at = greatest(last_activity_at, NEW.created_at) WHERE id = NEW.post_id;
    RETURN NULL;
END $$;
CREATE TRIGGER post_is_active AFTER INSERT ON comments FOR EACH ROW EXECUTE FUNCTION post_is_active();

-- 005_history.sql, not in a transaction: one for every 2,000 posts
ALTER TABLE posts ALTER COLUMN last_activity_at SET DEFAULT now();   -- run separately, after the trigger commits
DO $$
DECLARE
    last uuid := '00000000-0000-0000-0000-000000000000';
    upto uuid;
BEGIN
    LOOP
        SELECT max(id::text)::uuid INTO upto FROM (SELECT id FROM posts WHERE id > last ORDER BY id LIMIT 2000) batch;
        EXIT WHEN upto IS NULL;
        UPDATE posts SET last_activity_at = greatest(created_at, (SELECT max(c.created_at) FROM comments c WHERE c.post_id = posts.id))
        WHERE id > last AND id <= upto AND last_activity_at IS NULL;
        COMMIT;
        last := upto;
    END LOOP;
END $$;

-- 006_index.sql, not in a transaction, one statement after another
DROP INDEX CONCURRENTLY IF EXISTS posts_by_activity;                 -- an interrupted CONCURRENTLY leaves an INVALID index behind
CREATE INDEX CONCURRENTLY posts_by_activity ON posts (last_activity_at DESC, id DESC);
```

Between 003 and 004, version 2.3 can create a post and immediately comment on it. The column must stay NULL for that post so
the backfill sees it. Set the default only after the trigger is live. In 005 run the ALTER and the DO block as separate
commands on an autocommit connection so that each batch can commit.

And `migrate()`: each file in its own transaction (or in none), recorded as done at once, under a short `lock_timeout`, again and again:

```python
conn.execute("SET lock_timeout = '500ms'")
...
while True:
    try:
        with conn.transaction():
            conn.execute(sql)
            conn.execute("INSERT INTO migrations (name) VALUES (%s)", (f.name,))
        return
    except psycopg.errors.LockNotAvailable:
        time.sleep(1)                    # let the queue go
```

✔ The same 60 seconds: 720 requests, none failed, 99% within 459 ms, and the report has finished. The log of 2.4: eleven times *the table is busy*, then the column, the trigger and 4 s of
batches, 0.3 s of index. What people still feel is the half second of every attempt; a shorter timeout makes it smaller.

Without the loop it works too ✔: the process ends with an error and is started again. Then every step has to be repeatable, and somebody gets an alert for every attempt.

## 4. Which step holds what

| Statement | ✔ Time here | Lock on `posts` | Who waits meanwhile |
|---|---|---|---|
| `ADD COLUMN` without a default, or with one that is not volatile | 2 ms | `ACCESS EXCLUSIVE` | everybody, and everybody behind it |
| `UPDATE` of all rows | 7 s | `ROW EXCLUSIVE`, and every **row** | everybody who likes or comments |
| `SET NOT NULL` | 0.1 s | `ACCESS EXCLUSIVE`, and it reads the whole table | everybody |
| `CREATE INDEX` | 0.2 s | `SHARE` | everybody who writes |
| `CREATE INDEX CONCURRENTLY` | 0.3 s, and the wait for older transactions | `SHARE UPDATE EXCLUSIVE` | nobody; but it waits for the report |

The times grow with the table, except the first one. With 400,000 posts a plain `CREATE INDEX` in a transaction of its own is green here ✔: nobody notices 0.2 s. With 400 million it is
many minutes without a like. The check cannot tell you that; the table above can.

`NOT NULL` is gone, on purpose. It belongs into a later release, when the last 2.3 is gone, and without a long lock: `ADD CONSTRAINT … CHECK (last_activity_at IS NOT NULL) NOT VALID` (short),
`VALIDATE CONSTRAINT` (long, but blocks nobody), `SET NOT NULL` (short: it finds the constraint and does not read the table), then drop the constraint.

## 5. Repairs that look right

- **Only a `lock_timeout` and a retry.** ✔ The report no longer hurts. Then the `ALTER` gets through, and the same transaction goes on with the `UPDATE`, still holding `ACCESS EXCLUSIVE`: up to 7.7 s for everybody.
- **A `lock_timeout` of 5 s.** ✔ No errors, and 99% of the answers within 4.7 s instead of one: each attempt stops the service for 5 s.
- **Separate transactions without a `lock_timeout`.** ✔ 60 requests failed: the first `ALTER` waits as long as before.
- **End the report first** (`pg_terminate_backend` in the migration). ✔ People notice nothing, the analysts do. Tomorrow it is a payment run.
- **`ADD COLUMN … DEFAULT now()` in one statement.** It is as fast as without. But all old posts get the time of the migration, nothing is `NULL`, and the batches find nothing to fill ✔: the list
  *What people talk about* shows random posts. First the column, then its default.
- **No trigger**, only the new code. ✔ Everything green in the tests of 2.4, and 8 posts with a wrong time: those that people commented on through 2.3. This is the mistake that nobody reports: it only
  looks a little strange.
- **The filling before the trigger.** The comments between the two are lost. The order is: the column, whatever keeps it right from now on, then the past.
- **The column and the trigger in one transaction.** ✔ Green here, and still a bad idea: it holds `posts` while it waits for `comments`, and a person who comments takes them in the other order. Two locks, two orders: a deadlock waits for
  its day. One transaction, one table.

## 6. The pattern: expand, move, contract

1. **Expand.** The schema gets something new that the old code does not notice: a column that may be empty or has a default, a table, an index.
2. **Move.** Both versions run. The new data is kept right (a trigger, or the code of a release in between), then the past is filled.
3. **Contract.** When the last old version is gone: `NOT NULL`, the trigger away, the old column away.

It takes two or three releases. In return each of them can be rolled back: 2.3 works on the schema of 2.4. Could you have rolled back the original release at 11:30?

The long part does not have to happen at the start. Many teams keep the schema in the release and fill the past with a job next to it, which can be stopped, slowed down and watched.
With replicas it also has to be slow enough for them: 400,000 changed rows go through the WAL too.

## 7. Left for you

- Who keeps `idle in transaction` open in your production, and for how long? Would you set `idle_in_transaction_session_timeout`, and for whom?
- Your migration tool: does it run a file in a transaction? Does it set a `lock_timeout`? What does it do after a failure?
- MySQL: `ALGORITHM=INSTANT` adds a column without touching the rows. Does that protect you from the queue? (Look for *metadata lock*.)

## Interview questions

1. An `ALTER TABLE` that takes 2 ms has stopped a service for a minute. How? Who waited for whom?
2. Why does a transaction that only reads block a migration? Does it matter that it is idle?
3. You have killed the client, and its statement is still in the queue. Why? What do you do?
4. What does `lock_timeout` limit, and how does it differ from `statement_timeout`? Which value do you choose?
5. How do you add a `NOT NULL` column to a table with 500 million rows while people use it?
6. What does `CREATE INDEX CONCURRENTLY` do differently, what does it cost, and what is left when it fails?
7. During a rollout two versions of the code use one schema. Which changes of a schema are safe, and which need more than one release? How do you rename a column?
8. You fill a new column for all old rows. Why in batches? How do you not overwrite what people change meanwhile?
