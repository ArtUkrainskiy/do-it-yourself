# 07 — 24-hour stories

> **Theme:** Kadr social network · **Level:** 4/5 · **DB:** your choice (postgres / mysql / mongo)
> · **Also:** the mock push gateway of lab 06
> · **Needs:** labs 01–06 in the same service

## The story

Stories: a photo or a short video that disappears after 24 hours. A row of circles on top of the feed — bright
while there is something you have not seen. The author sees who has watched. Some stories are for "close friends"
only, and those friends get a push. And stories can be scheduled: written tonight, published at 9 in the morning.

The new difficulty is **time**. Data that expires: hide it exactly on time, and get rid of it without hurting the
database. Work that has to happen at a given moment — not before, not much later, and once — even if the service
restarts in between.

The contract: [`contract/openapi.yaml`](contract/openapi.yaml). It **adds to** the contracts of labs 01–06.

## What to do

1. Read the contract: **Life of a story**, **Who sees a story**, **Close friends and push**.
2. Design before you write code. Answer for yourself:
   - an expired story: delete it at expiry, or filter it out? What does a DELETE of a million rows a day cost
     your database? What do partitions or a TTL index change?
   - the tray: one query for "all active stories of everyone I follow, with a flag whether I have seen each"?
   - a story scheduled for 9:00: what runs at 9:00, and how does it find the due stories? What if two copies of
     your service run it at once, or the process dies in the middle?
   - the push is sent "to every close friend who can see it **at that moment**": when do you read the list?
3. Go step by step: `./poly check social/07`.
4. When everything is green — `./poly solve social/07`.

## How the tests deal with time

Nobody waits 24 hours. Stories can be created with `published_at` in the past (an import from the old app) or in the
future (scheduled). The runner gives the tests times relative to the start of each step — `{{ago_23h}}`,
`{{ago_25h}}`, `{{in_10s}}`. One story is published 23:59:50 ago and expires while the test watches; one is scheduled
10 seconds ahead and must appear, and push, on time.

## Steps

| # | Step | What to do |
|---|---|---|
| 1 | stories | create, validate, who sees what, delete |
| 2 | expiry | 24 hours: imported stories, a story that expires during the test, viewers for 48 hours |
| 3 | views | a view once; viewers and the count, for the author only |
| 4 | tray | own first, unseen next, then the rest |
| 5 | friends | the close friends list; a push to each friend who can see the story |
| 6 | scheduled | invisible until `published_at`, then published and pushed on time — and not before |

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract (~180 requests, 6 steps), time limits | ready: `./poly check` |
| 2 — Volume | tens of millions of stories a day expiring continuously; the tray of a user who follows thousands; thousands of stories scheduled for the same minute | planned |

## Useful commands

```bash
./poly check -v                 # full requests and responses of the failing step
./poly mock logs -f             # pushes as they arrive
./poly db shell
```
