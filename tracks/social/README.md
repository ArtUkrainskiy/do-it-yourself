# Theme 1 — "Kadr" social network

> Level: from simple to medium. You start from scratch: a contract and raw reference data.

## The story

You are the first backend developer at **Kadr**, a startup building a photo social network. The frontend
and mobile teams have already agreed on the API contract and are building against it. Your job:
**design the DB and write the service** so that it meets the contract, survives growth, and does not
break the data.

The product grows from lab to lab. In each one the contract gets new features or new volumes, and
sometimes an incident. Your previous decisions stay with you: a schema that was convenient for the MVP
may get in the way three labs later. That is the point.

| # | Lab | What happens in the story |
|---|---|---|
| 01 | [Profiles and registration](01-profiles/) | MVP: reference data, sign-up, profiles, people search |
| 02 | [Posts and hashtags](02-posts/) | users start posting photos and videos; the old app's posts move over |
| 03 | [Follows, private accounts, blocks](03-graph/) | social graph and visibility |
| 04 | [Likes and comments](04-likes/) | counters, viral posts, everyone at once |
| 05 | [Home feed](05-feed/) | the most loaded endpoint in the product |
| 06 | [Notifications](06-notifications/) | "X and 5 others liked your photo" |
| 07 | [24-hour stories](07-stories/) | content that disappears |
| 08 | [Search, trends, analytics](08-search/) | people search, trends, the search cluster |
| 09 | Contract v2 on live data | migration without downtime |
| 10 | Break/fix | grew into a theme of its own, which needs no other lab: [Incidents](../incidents/) |

## How a lab works

```bash
./poly start social/01 postgres  # or mysql / mongo — your choice
./poly db url                    # connection string for your service
# ... design the schema, write the service on :8080 (any language) ...
./poly check                     # step by step: what is green, what is next (or keep ./poly watch open)
./poly solve social/01           # walkthrough and interview questions — LAST
```

The tests talk to your service **only over HTTP**. They don't care how your schema is built,
but they do check that the data cannot be broken through the API.
