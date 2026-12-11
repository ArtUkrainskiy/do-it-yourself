# 02 — Posts and hashtags

> **Theme:** Kadr social network · **Level:** 3/5 · **DB:** your choice (postgres / mysql / mongo)
> · **Needs:** lab 01 (users, countries) in the same service

## The story

The MVP took off, and people want to post. The mobile app uploads photos and videos to the CDN itself
and sends the service only the metadata. At the same time, the old app's posts are being moved over
with their original dates. Product wants hashtags with autocomplete, a feed for every hashtag, search,
statistics for authors and a "digest" screen showing several hashtags at once.

The contract: [`contract/openapi.yaml`](contract/openapi.yaml). It **adds to** the lab 01 contract:
keep building the same service, on the same DB.

This is the first lab where the queries are harder than the writes. Behind each endpoint there is an
index or a query technique that is worth knowing for an interview.

## What to do

1. Read the contract, especially the **visibility** and **hashtag rules** at the top.
2. Design the storage before you write code. Answer for yourself:
   - where do the media items live: a table, a JSON column, embedded documents? What do you need to filter by them?
   - hashtags: a link table, an array column, an array in the document? How do you get
     "posts that have **all** of these tags" from it, and "**any** of them"?
   - how will a hashtag counter take a deleted author into account and still be cheap?
   - which indexes does each feed need, and in what **column order**?
   - what is a "day" and a "week" in the statistics, if the server and the DB run in different time zones?
3. Go step by step: `./poly check social/02` (or `./poly start social/02` once, then just `./poly check`).
4. When everything is green — `./poly solve social/02`.

## Things the contract is strict about

- Posts of a deleted user disappear **everywhere** — single post, feeds, search, counters, autocomplete,
  digest — and come back when the user is restored.
- Hashtags are extracted by exact rules: letters of any alphabet, lower case, `café` ≠ `cafe`,
  `#2024` is not a tag, at most 30 per post.
- `created_at` can be in the past (import) and comes with any offset; it is stored and returned in UTC.
  Several posts may have exactly the same `created_at`, and pagination must not lose or repeat them.
- Search: `q` is a literal substring (`%` and `_` are ordinary characters), the time range is `[from, to)`.
- Statistics: weeks without posts are in the answer with zeros; days are UTC days.
- Text length is in characters, not bytes: 2200 Cyrillic letters are valid.

## Steps

| # | Step | What to do |
|---|---|---|
| 1 | posts | create / read / edit / delete, media validation, import with `created_at`, hidden authors |
| 2 | hashtags | extraction rules, counters that follow edits and deletions, autocomplete |
| 3 | feeds | author feed and hashtag feed, a cursor that survives equal timestamps |
| 4 | search | tags AND/ANY, substring, country, media kind, time range |
| 5 | stats | posts by week with empty weeks, top hashtags, the longest streak of days |
| 6 | digest | the latest N posts for each of several tags in one request |
| 7 | related | tags that appear together with a tag, by the number of shared posts |

Before step 1 the runner loads the countries from lab 01 through your API. The tests create their own users
through `POST /users`.

## Stages

| Stage | What is checked | Status |
|---|---|---|
| 1 — Correctness | the contract (~230 requests, 7 steps) | ready: `./poly check` |
| 2 — Volume | the history imported through `POST /import/...` (scale s: 50,000 users, 420,000 posts with celebrities and viral tags), then load in steps and a report | ready: `./poly import`, `./poly load` |

## Useful commands

```bash
./poly check -v                 # full requests and responses of the failing step
./poly db shell                 # psql / mysql / mongosh
./poly db logs                  # slow queries and plans
./poly test social/02           # all tests at once, without steps
```
