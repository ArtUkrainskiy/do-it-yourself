# 06 — Notifications

> **Theme:** Kadr social network · **Level:** 4/5 · **DB:** your choice (postgres / mysql / mongo)
> · **Also:** a mock push gateway (started for you), a queue if you want one
> · **Needs:** labs 01–05 in the same service

## The story

"anna and 5 others liked your post". Every like, comment, reply and follow becomes a notification; similar
ones are grouped while they are unread; the app shows a red badge with the number of unread ones. And the phone
buzzes: the service sends a push through an external gateway — like APNs or FCM — which is slow sometimes,
fails sometimes, and sometimes delivers a push and still answers with an error.

Two new difficulties. **Aggregation**: a notification is not a row per event but a group that events join and
leave. **An unreliable external system**: the push must arrive, and arrive once, whatever the gateway does —
without making the user's like wait for it.

The contract: [`contract/openapi.yaml`](contract/openapi.yaml). It **adds to** the contracts of labs 01–05.

## The push gateway

`./poly start social/06` starts a mock gateway on `http://127.0.0.1:18090` next to the DB. Your service calls
`POST /push` on it (the format is in the contract). The mock records every attempt and can be told to fail —
the tests do that in step 5, and you can too:

```bash
./poly mock logs -f                                        # every request it gets, live
./poly mock mode '{"fail_first": 2, "fail": "after"}'      # the first 2 attempts of every push: delivered, but 500
./poly mock mode '{"delay_ms": 3000}'                      # answers in 3 s
./poly mock mode '{"down": true}'                          # 503 to everything
./poly mock mode '{}'                                      # back to normal
```

## What to do

1. Read the contract: **Groups**, **Read** and **Push** at the top.
2. Design before you write code. Answer for yourself:
   - how do you store a group: a row per group plus a row per event? A counter? What happens to `actor_count`
     when a like is undone, when an actor is deleted, when the recipient blocks someone?
   - "one unread group per kind": what makes sure two likes at the same moment do not create two groups?
   - where does the push get sent from? If it is sent inside the like request, what happens to the like when
     the gateway is slow, and to the push when the process dies right after the commit?
   - a retry after a timeout: was the push delivered or not? What makes a retry safe?
3. Go step by step: `./poly check social/06`.
4. When everything is green — `./poly solve social/06`.

## Things the contract is strict about

- Undoing an event (unlike, deleted comment, unfollow, approved request) removes it from its group, read or not.
- A read group gets no new events; the next one starts a new group — and a new push.
- `read` takes a moment (`up_to`), not "everything": what arrived after the app's screen stays unread.
- One push per new group, delivered once (same `Idempotency-Key` on every retry), within 10 s; the API never
  waits for the gateway.

## Steps

| # | Step | What to do |
|---|---|---|
| 1 | likes | like groups: actors, counts, undo, hidden actors, pages |
| 2 | kinds | comments, replies, follows, follow requests |
| 3 | read | the badge, reading up to a moment, new groups after reading |
| 4 | push | one push per new group, the texts |
| 5 | gateway | failures: before and after delivery, a slow gateway, a gateway that is down |
| 6 | race | 20 likes at once: one group, one push |

In-app notifications may lag up to 5 s, pushes up to 10 s: the tests that wait retry until then.

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract (~220 requests, 6 steps), gateway failures, a race | ready: `./poly check` |
| 2 — Load | a viral post: thousands of likes a minute into one group; the badge read on every app open; a gateway down for minutes | planned |

## Useful commands

```bash
./poly status                   # DB, queue, the gateway mock and their addresses
./poly check -v                 # full requests and responses of the failing step
./poly mock logs -f             # what the gateway gets
./poly mock reset               # make it forget everything
```
