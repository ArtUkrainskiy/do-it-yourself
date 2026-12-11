# 05 — Home feed

> **Theme:** Kadr social network · **Level:** 4/5 · **DB:** your choice (postgres / mysql / mongo)
> · **Also available:** a cache (valkey / memcached) and a queue (redpanda / rabbitmq / nats)
> · **Needs:** labs 01–04 in the same service

## The story

The home feed: open the app and see what the people you follow have posted. It is the first screen and the
most loaded endpoint in the product — read far more often than anything is written.

There are two classic ways to build it. **Fan-out on read**: at every request, gather the posts of everyone
you follow and merge them. **Fan-out on write**: when someone posts, push the post into the precomputed feed of
each follower (through a queue, into a cache), and a read is just a lookup. The first is simple and exact;
the second is fast to read but lags, and every change to who follows whom has to reach the precomputed feeds.

The contract allows both: it says what must be in the feed and **how stale it may be**. From this lab on,
`./poly start` also brings up a cache and a queue. Use them or not — at stage 1 a single SQL query passes;
at stage 2 (millions of posts, users following thousands, authors with millions of followers) it does not.

The contract: [`contract/openapi.yaml`](contract/openapi.yaml). It **adds to** the contracts of labs 01–04:
keep building the same service, on the same DB.

## What to do

1. Read the contract, especially **What is in the feed** and **When changes show up** at the top.
2. Start the lab: `./poly start social/05 [postgres|mysql|mongo] [valkey|memcached] [redpanda|rabbitmq|nats]`.
   It prints where the DB, the cache and the queue are; `./poly status` shows it again.
3. Design before you write code. Answer for yourself:
   - fan-out on read: which query, which indexes? What does it cost for someone who follows 2,000 accounts?
   - fan-out on write: what is pushed where, and what happens on follow, unfollow, post delete, user delete,
     block? What do you **not** push, and check at read time instead?
   - your own post must be in your feed at once, while others may lag 5 s. How, if the feed is built by a
     consumer of a queue?
   - you write to the DB and publish to the queue. What if the process dies between the two?
   - an author with 5 million followers posts. How many writes is that, and how long until the last follower
     sees it?
4. Go step by step: `./poly check social/05` (or `./poly start social/05` once, then just `./poly check`).
5. When everything is green — `./poly solve social/05`.

## Things the contract is strict about

- `following`, not `requested`; the viewer's own posts are included; posts older than 30 days are not.
- Imported posts (with `created_at` in the past) go to their place by `created_at`, not to the top.
- Lag: own changes — none; everything else — up to 5 s; the content of a post — always current.
- A cursor is a position: new posts on top do not shift the next page.
- "N new posts" compares `created_at` to the millisecond, as the API shows it.

## Steps

| # | Step | What to do |
|---|---|---|
| 1 | feed | `GET /feed`: own posts and followed accounts, 30 days, visibility, cursor |
| 2 | changes | follows, unfollows, deletes, blocks reach the feed within 5 s; content always current |
| 3 | own | read your writes: your own post at once |
| 4 | pages | stable pages: new posts on top, deletes, equal `created_at` |
| 5 | new | `GET /feed/new-count`: the "5 new posts" button |
| 6 | fanout | an author with 60 followers, a reader of 60 authors |

The tests that wait for a change retry for up to 5 seconds. The tests of labs 01–04 must stay green.

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract (~440 requests, 6 steps), lag limits | ready: `./poly check` |
| 2 — Load | millions of posts, users following thousands, celebrities with millions of followers; feed latency and lag under load | planned |

## Useful commands

```bash
./poly status                   # what is running and where
./poly check -v                 # full requests and responses of the failing step
./poly db shell                 # psql / mysql / mongosh
./poly cache shell              # valkey-cli (memcached: text protocol)
./poly queue shell              # rpk / rabbitmqctl / a shell in the NATS container
./poly cache reset              # empty the cache: your feed must rebuild itself
./poly queue reset              # recreate the queue with no data
```
