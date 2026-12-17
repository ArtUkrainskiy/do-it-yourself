# 04 — Likes and comments

> **Theme:** Kadr social network · **Level:** 3/5 · **DB:** your choice (postgres / mysql / mongo)
> · **Needs:** labs 01–03 in the same service

## The story

Posts get likes and comments. Every post in every response now shows how many likes and comments it has
and whether you liked it. Comments have replies, one level deep: a reply to a reply goes to the same
thread, as in most apps. And there is a new screen, "hot": the posts that got the most likes in a period.

The new difficulty is **many people writing to the same row at once**. A post that goes viral gets
hundreds of likes a second; people double-tap. The last step sends likes and comments in parallel and
then checks that nothing was lost or doubled and that every counter matches its list.

The contract: [`contract/openapi.yaml`](contract/openapi.yaml). It **adds to** the contracts of labs 01–03:
keep building the same service, on the same DB.

## What to do

1. Read the contract, especially **Counters on a post** and **Comments and replies** at the top.
2. Design before you write code. Answer for yourself:
   - the counters: count on every read, or store them on the post? If you store them, what keeps them exact
     when two likes come at once, when a like is repeated, when the liker is deleted or restored?
   - how do you tell "liked now" (201) from "already liked" (200) in one statement, without a race between
     a check and an insert?
   - after a write, which snapshot does your response read? Does it see a like that another request committed
     a moment ago?
   - a thread with a parent and replies: which columns, which index serves "the replies of a thread, oldest
     first"? What does a deleted comment with replies look like?
   - "hot posts" counts likes **given** in a period, not likes a post has in total. Which index does that
     need?
3. Go step by step: `./poly check social/04` (or `./poly start social/04` once, then just `./poly check`).
4. When everything is green — `./poly solve social/04` (stage 1). After stage 2: `./poly solve social/04 --stage 2`.

## Things the contract is strict about

- Likes are idempotent both ways: a repeated like is 200 and changes nothing, a repeated unlike is 200.
- Counters are the same for every viewer. Deleted users do not count and count again when restored.
  Blocks can hide entries from a particular viewer's list without changing the total.
- A response to a write already shows the new counters, including writes by other people that finished
  before it.
- A comment is **gone** if it was deleted or its author is deleted. A gone top-level comment stays as a
  placeholder while it has replies.
- Visibility is lab 03's: a post you may not see cannot be liked, commented, or have its likes and comments
  read (404).

## Steps

| # | Step | What to do |
|---|---|---|
| 1 | likes | like / unlike; `like_count`, `comment_count`, `liked_by_me` on every post |
| 2 | likers | who liked, newest first, with a cursor |
| 3 | comments | comments and replies, threads, `reply_to`, cursors, validation |
| 4 | delete | deleting comments, placeholders, comments of deleted users |
| 5 | race | everyone at once: parallel likes, double taps, comments |
| 6 | hot | posts with the most likes given in a period |

The tests create their own users and posts. The tests of labs 01–03 must stay green (`./poly check --all`): every
post now has three more fields.

Step 5 runs about 40 hurl files at the same time (`POLY_RACE_JOBS`, 16 by default). A race may pass by
luck on one run and fail on the next: run it a few times.

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract (~410 requests, 6 steps), races | ready: `./poly check` |
| 2 — Volume | 1.8 million likes and a viral post: import, load in steps, the report; walkthrough with measurements on three DBs | ready: `./poly load` |

## Stage 2: volume

When stage 1 is green, and after lab 03's stage 2. Two more entities come in: **`POST /import/likes`** and
**`POST /import/comments`** — see [`../stage2/import.yaml`](../stage2/import.yaml). A like has no id of its own: a
line whose post and user are already stored is skipped. A reply may arrive in a batch sent at the same time as the
comment it answers: do not check a foreign key from a comment to a comment per batch.

```bash
./poly db reset
./poly import social/04             # + 1,799,800 likes and 157,083 comments; resumable
./poly verify                       # are the answers right on all of this data? (about a minute)
./poly snapshot save                # social-04-s-1-<engine>
./poly load social/04 --label "first"
./poly snapshot restore             # then restart your service: your migrations run again
./poly load social/04 --label "after: ..."
./poly report --compare <the first run>
```

The load measures speed, not answers. `./poly verify` checks the answers at this volume: it computes the right ones from the
data files and asks your service — whole feeds and lists, counters, rankings, deleted and private accounts. Run it after the
import, after every change that makes something faster, and after a load: then it checks that nothing of the import is lost and
that the counters still agree with their lists. A request your service gives up on (a dropped connection, 503, 504, 30 s)
is shown as "without an answer": too slow, not wrong. It only reads. `./poly check --all` tests the contract itself: it works on the
imported database too, but it writes (restore the snapshot before the next load).

One post went viral the day before the import: 9,982 likes in a day. The load opens hot posts with their counters,
likes them (the viral ones all the time), asks who liked them, reads and writes comments, and asks for "hot" over the
last day, week and month. Try the hot row yourself too: many likes of one post at the same moment.

## Useful commands

```bash
./poly check -v                 # full requests and responses of the failing step
./poly db shell                 # psql / mysql / mongosh
./poly db logs                  # slow queries and plans
./poly test social/04           # all steps in a row, without stopping between them
```
