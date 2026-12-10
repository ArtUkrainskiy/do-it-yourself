# 03 — Follows, private accounts, blocks

> **Theme:** Kadr social network · **Level:** 3/5 · **DB:** your choice (postgres / mysql / mongo)
> · **Needs:** labs 01 and 02 in the same service

## The story

Kadr gets a social graph. People follow each other; some accounts go private and approve every follower
by hand; people block each other. Two screens are new: the "whom to follow" list and the line
"Followed by anna, bob and 12 others" on a profile.

Lab 02 had one global rule of who sees a post: the author is not deleted. Now **the answer depends on
who is asking**, and every post endpoint you wrote in lab 02 has to learn that.

The contract: [`contract/openapi.yaml`](contract/openapi.yaml). It **adds to** the contracts of labs 01
and 02 and changes a few of their rules: keep building the same service, on the same DB.

## What to do

1. Read the contract, especially **Who is asking**, **Relations** and **Visibility** at the top.
2. Design before you write code. Answer for yourself:
   - one table/collection for follows and requests, or two? What happens to a request when it is approved?
   - which indexes do "my followers" and "whom I follow" need? Are they the same index?
   - a post feed must now check "is the author public, or do I follow them, and is there no block either
     way" for every author in it. How do you express that in one query, and what does it cost?
   - followers count: count on every read, or store a counter? What keeps a stored counter correct when a
     follower is deleted, restored, or blocks the account?
   - friends of friends: two hops in a table, in documents, in a graph? How big can the middle get?
3. Go step by step: `./poly check social/03` (or `./poly start social/03` once, then just `./poly check`).
4. When everything is green — `./poly solve social/03`.

## Things the contract is strict about

- `X-Viewer` is who is asking. Unknown or deleted → 401 on **every** endpoint, even a public one.
- A request (`requested`) is not a follow: it does not count, does not open private content,
  does not make you a mutual friend.
- A block works both ways for posts and follows, but it **hides only the blocker**: for the blocked user
  the blocker does not exist (404), while the blocker still sees the blocked user's profile.
- A private account's posts, stats and lists → 403 `private` (the account exists); a hidden user → 404 (they do
  not); a single post you may not see → 404.
- Hashtag counters count only public authors and are the same for everyone; feeds and search depend on
  the viewer.
- Deleted users disappear from counters, lists, suggestions and "followed by", and come back on restore.

## Steps

| # | Step | What to do |
|---|---|---|
| 1 | follow | `X-Viewer`, follow / unfollow / remove a follower, counters |
| 2 | requests | private accounts: requests, approve, decline, going public |
| 3 | lists | followers and following with a cursor; closed lists of private accounts |
| 4 | blocks | blocks in both directions, what they remove, what unblocking does not restore |
| 5 | visibility | every post endpoint of lab 02 depends on the viewer |
| 6 | discovery | suggestions by mutual follows; "followed by people you follow" |
| 7 | known | the full list of followers you know, with a cursor |

The tests create their own users and posts. The lab 01 and lab 02 tests must stay green: run
`./poly check social/01` and `./poly check social/02` after step 5.

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract (~320 requests, 7 steps) | ready: `./poly check` |
| 2 — Volume | celebrities with millions of followers, people following thousands; feeds and suggestions under that skew | planned |

## Useful commands

```bash
./poly check -v                 # full requests and responses of the failing step
./poly db shell                 # psql / mysql / mongosh
./poly db logs                  # slow queries and plans
./poly test social/03           # all tests at once, without steps
```
