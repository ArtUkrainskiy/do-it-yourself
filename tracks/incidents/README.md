# Incidents

> You do not build anything here: you get a running service written by someone else, and something is wrong with it.
> No other lab is needed. What you need: to read Python and SQL. The services are small (a few hundred lines, no
> framework, no ORM), in Python with PostgreSQL.

| # | Incident | The symptom |
|---|---|---|
| 01 | [The app froze](01-slow-gateway/) | "Nothing opens, not even profiles" |
| 02 | [The numbers do not add up](02-wrong-counters/) | "19 likes, and 71 people in the list" |
| 03 | [The feed is slow since Monday](03-slow-feed/) | "On staging everything answers in 10 ms" |
| 04 | [A migration stopped the service](04-stopped-by-a-migration/) | "It adds one column. On staging it takes 2 ms" |

More are planned: a table that grows for no reason, deadlocks, duplicate
pushes. They are independent: take them in any order.

## How it works

```bash
./poly start incidents/01     # copies the service to solutions/incidents/…, starts it, PostgreSQL and the rest
./poly reproduce              # people use the app while it happens: look at what they see
# … find the cause, repair the code in solutions/incidents/01-slow-gateway/ …
./poly check                  # builds and restarts the service, then checks the symptom and everything around it
./poly hint                   # one hint at a time, from "where to look" to "what to do"
./poly solve incidents/01     # walkthrough, with measurements and interview questions — LAST
```

Work as you would on call. First the symptom, then the evidence (the log of the service, what the database is doing at
that moment), then the cause, and only then the code. Write down what you think the cause is **before** you repair it: the
walkthrough is worth more when you can compare.

- The service runs in a container, built from your folder. `./poly app logs -f`, `./poly app shell` (psql in its
  database), `./poly app restart`, `./poly app diff` (what you have changed).
- The schema changes through `migrations/*.sql`, applied in the order of their names when the service starts. A file that
  has been applied is not applied again: while you experiment, `./poly app reset` gives the database from before the
  incident back (your code stays).
- The service has a database of its own: data you have imported for the other labs is not touched. It uses the port of your
  own service (8080): stop yours first. Some incidents run two copies of the service, the second one on 18082
  (`POLY_APP2_PORT`). In 04 the first copy is the version in production and the second one your release.
- The checks look at behaviour only. Several repairs are right; some that make the symptom go away are not, and the checks
  know the common ones.
- `solutions/` is not part of this repository. `git init` there, commit the service as you got it, and you will see your
  repair as a diff.
