# 02 — The numbers do not add up

> **Level:** 3/5 · **Given:** a service in Python, PostgreSQL; it runs in two copies
> · **Needs:** nothing, no other lab

## The ticket

> **Counters are wrong** · priority: medium, for half a year already
>
> Support: "An author writes: 'the post says 19 likes, I open the list and count 71 people'. We have a hundred of these.
> Somebody has a post with −1 likes and has made a T-shirt of it."
>
> Support: "And in some lists the same person is twice."
>
> A developer, in March: "I cannot reproduce it. I like a post, the number goes up by one. I unlike it, it goes down by one. The tests
> are green."
>
> The same developer, in May: "It happens to popular posts only. I corrected the numbers by hand in the database. A week later they
> were wrong again."
>
> Product: "We pay authors by `likes_received` from July on. It has to be right by then — for the old posts too."

## What to do

1. `./poly start incidents/02`, then `./poly reproduce`: people act on three new posts, then the numbers are compared with the lists.
2. Why can the developer not reproduce it? Read `like()` in `kadr/posts.py` and run it in your head **twice at the same time**, line by line. Write
   down an order of the steps that loses a like. Then one that puts the same person into the list twice.
3. Find every place with the same problem: there are more than one.
4. Read [what the numbers mean](contract/openapi.yaml). Answer before you write code:
   - who makes sure that a person likes a post once: the code or the database? What does the second of two simultaneous requests get?
   - the service runs in two copies. Which repairs does that rule out?
   - you have repaired the code. What about the numbers that are wrong already, and the people who are twice in a list? In which order do you
     repair these?
5. Repair it in `solutions/incidents/02-wrong-counters/`. Data is repaired by a migration, like the schema:
   `migrations/003_….sql`.
6. `./poly check`, `./poly reproduce`, then `./poly solve incidents/02`.

## The service

```
kadr/posts.py       posts, likes, comments: the heart of the incident
kadr/users.py       profiles, with likes_received
kadr/db.py          the connection pool, transactions (READ COMMITTED, the default), migrations
kadr/main.py        HTTP: routes, errors, the access log
migrations/         the schema, and the history: 1,000 users, 5,000 posts, 50,000 likes, with a year of traces of the bug
```

You may change everything except the API.

## What is checked

| # | Step | What |
|---|---|---|
| 1 | contract | one request after another, through both copies |
| 2 | crowd | 20 people on the same posts at the same moment: every number equals the length of its list, nobody gets an error |
| 3 | taps | the same like, unlike or deletion 16 times at once: it counts once, nobody gets an error |
| 4 | history | the posts and authors from before your release |

Steps 2 and 3 are races: most wrong repairs fail every time, but the subtle ones sometimes pass by luck. When everything is green, run
`./poly check` three more times.

A migration that has been applied is not applied again. While you work on it: `./poly app reset` gives the damaged data back.

## Useful commands

```bash
./poly app shell                        # psql: find the wrong posts yourself, before you repair them
./poly app logs -f                      # the first copy; the second: ./poly app logs 2 -f
curl -XPOST -H 'X-Viewer: user_5' localhost:8080/posts/<id>/likes       # the second copy listens on :18082
```
