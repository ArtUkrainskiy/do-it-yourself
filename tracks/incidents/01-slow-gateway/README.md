# 01 — The app froze

> **Level:** 3/5 · **Given:** a service in Python, PostgreSQL, an external push gateway (a mock)
> · **Needs:** nothing, no other lab

## The ticket

> **Kadr is down, again** · priority: high
>
> Support, 14:20: "People write that nothing opens. Not the profile, not a post, not the likes. Just a spinner, sometimes
> an error. It started at about 14:05."
>
> On call, 14:31: "The database is fine, CPU 3%. The service is alive, CPU 2%, no exceptions at first, then some 500s.
> I restarted it: it worked for half a minute, then the same."
>
> On call, 14:52: "It went away by itself. The push provider writes that they had 'increased response times' from 14:04 to 14:50.
> But profiles have nothing to do with pushes?"
>
> Support, 16:10: "Now some authors complain they got no pushes at all last Tuesday, when the provider was down for an hour. Likes are
> there, pushes never came. Is it the same thing?"

You are the next one on call. The provider will be slow again, and it will be down again.

## What to do

1. `./poly start incidents/01`, then `./poly reproduce`: 45 seconds of people using the app, the push gateway becomes slow in
   the middle.
2. Find out **why a profile waits for a push**. Run it again and look at the service and at the database while it is
   frozen (it is frozen from the 10th to the 30th second):
   - what is each of the connections of the service doing?
   - the CPU is idle everywhere. What is everyone waiting for, and who holds it?
3. Read [the promises of the API](contract/openapi.yaml), the part about pushes. Answer before you write code:
   - which of "bigger pool", "shorter timeout", "send after the commit", "send from a background thread" is enough? What does each
     of them still break?
   - the process can die at any line. Where is the push at that moment?
   - the gateway has delivered the push, but its answer did not reach you. What now?
4. Repair the service in `solutions/incidents/01-slow-gateway/`.
5. `./poly check`, then `./poly reproduce` again and compare the tables.
6. `./poly solve incidents/01`.

## The service

```
kadr/main.py            HTTP: routes, errors, the access log (start here)
kadr/db.py              the connection pool, transactions, migrations
kadr/users.py posts.py  the API
kadr/notifications.py   the list in the app and the push
kadr/push.py            the client of the push gateway
migrations/             the schema, and the history: 1,000 users, 5,000 posts, 50,000 likes
```

You may change everything except the API: the code, the schema, add libraries to `requirements.txt`.

## What is checked

| # | Step | What |
|---|---|---|
| 1 | contract | a healthy gateway: the API and the pushes work; nobody gets pushes about old notifications |
| 2 | slow | the gateway takes 3 s, 24 people at once: every answer within a second, every push in the end |
| 3 | down | the gateway is down for a while: nobody notices, and after it every push arrives, once |
| 4 | crash | the process is killed (SIGKILL) with pushes waiting, and with one on its way: none is lost, none comes twice |

The first step is green from the start: it is there to stay green. Step 4 kills the container itself.

## Useful commands

```bash
./poly app logs -f                                  # the access log: method, path, status, time
./poly app shell                                    # psql: pg_stat_activity, pg_locks
./poly mock logs -f                                 # every request the gateway gets
./poly mock mode '{"delay_ms": 6000}'               # break it yourself: slow …
./poly mock mode '{"down": true}'                   # … or down
./poly mock mode '{}'                               # healthy
curl -XPOST -H 'X-Viewer: user_5' localhost:8080/posts/<id>/likes
```
