# 08 — Search, trends, analytics

> **Theme:** Kadr social network · **Level:** 4/5 · **DB:** your choice (postgres / mysql / mongo)
> · **Also:** a mock search cluster (`./poly mock up search`)
> · **Needs:** labs 01–07 in the same service

## The story

Kadr is big enough that people get lost in it. The search box has to find "anna" among a million users and put the
right Anna first. The home screen shows what is trending among the people you follow today. Authors want numbers:
how do my posts usually do — not on average, but "half of my posts get at most N likes".

And post search moves to the search team: they run a search cluster (think Elasticsearch) and build full-text search
on it. Your part is the data: every post, in the cluster, up to date — whatever happens to the cluster.

The new difficulty is **reading differently from how you write**. Prefix search and ranking, a sliding window,
percentiles — each wants its own shape of data. And a **projection** into a system you do not own: it fails, it
receives writes out of order, and it must still end up exactly right.

The contract: [`contract/openapi.yaml`](contract/openapi.yaml). It **adds to** the contracts of labs 01–07.

## What to do

1. Read the contract: **The search cluster** first — it is the biggest part.
2. Design before you write code. Answer for yourself:
   - "a word of the display name starts with q": which index can answer that? And `username` prefix?
   - the trends window slides every second: compute on read, or keep counters? Per what — tag, hour, author?
   - percentiles: what does your database give you, and is it the same number the contract asks for?
   - the index: what tells your service that a document must be rewritten? A username change touches every post
     of that user; a deleted liker touches every post they liked.
   - versions: where does a number that always grows come from, if two changes happen at once?
     Keep the same version when retrying an unchanged revision. The mock restarts its failure count for each version.
   - the cluster is down for a minute: where do the pending writes wait, and what happens if your service
     restarts meanwhile?
3. Go step by step: `./poly check social/08`.
4. When everything is green — `./poly solve social/08`.

## Steps

| # | Step | What to do |
|---|---|---|
| 1 | people | prefix search over usernames and words of display names, ranked |
| 2 | trends | hashtags of your network over a sliding 24 hours vs the 24 hours before |
| 3 | engagement | p50 / p90 / p99 of likes and comments, nearest rank |
| 4 | index | one document per post in the search cluster, within 5 s |
| 5 | index-people | a new username, privacy, a deleted author or liker — every affected document |
| 6 | index-failures | errors before and after a write, an outage, a slow cluster |

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract (~210 requests, 6 steps), time limits | ready: `./poly check` |
| 2 — Volume | millions of users in search; a user with 100k posts renames; a viral post — a like a millisecond; the cluster down for minutes; cohort analytics over years of history | planned |

## Useful commands

```bash
./poly mock logs search -f                       # every write the cluster gets
curl -s localhost:18091/_mock/docs/<post id>     # what the cluster has for a post
./poly mock mode search '{"down": true}'         # take it down yourself; '{}' brings it back
```
