# The feed: own posts and posts of the people V follows, newest first, visibility, pages, counters.
# Posts by others may show up with a lag of up to 5 s: those requests are retried.

POST {{host}}/users
{ "username": "fd{{run}}_v", "email": "fd{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "fd{{run}}_a", "email": "fd{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "fd{{run}}_b", "email": "fd{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "fd{{run}}_c", "email": "fd{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

PATCH {{host}}/users/fd{{run}}_c
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "fd{{run}}_d", "email": "fd{{run}}_d@example.com", "password": "12345678", "display_name": "D" }
HTTP 201

POST {{host}}/users
{ "username": "fd{{run}}_x", "email": "fd{{run}}_x@example.com", "password": "12345678", "display_name": "X" }
HTTP 201

# v follows a and b, has only requested c (private), does not follow d; x follows v
POST {{host}}/users/fd{{run}}_a/followers
X-Viewer: fd{{run}}_v
HTTP 201

POST {{host}}/users/fd{{run}}_b/followers
X-Viewer: fd{{run}}_v
HTTP 201

POST {{host}}/users/fd{{run}}_c/followers
X-Viewer: fd{{run}}_v
HTTP 202

POST {{host}}/users/fd{{run}}_v/followers
X-Viewer: fd{{run}}_x
HTTP 201

POST {{host}}/users/fd{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a1: jsonpath "$.id"

POST {{host}}/users/fd{{run}}_d/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
d1: jsonpath "$.id"

POST {{host}}/users/fd{{run}}_b/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
b1: jsonpath "$.id"

POST {{host}}/users/fd{{run}}_c/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
c1: jsonpath "$.id"

POST {{host}}/users/fd{{run}}_v/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
v1: jsonpath "$.id"

POST {{host}}/users/fd{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a2: jsonpath "$.id"

# own posts and those of `following` accounts; not d (not followed), not c (only requested)
GET {{host}}/feed
X-Viewer: fd{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].id" == "{{a2}}"
jsonpath "$.items[1].id" == "{{v1}}"
jsonpath "$.items[2].id" == "{{b1}}"
jsonpath "$.items[3].id" == "{{a1}}"

# a follows nobody: only own posts. x follows v: v's posts
GET {{host}}/feed
X-Viewer: fd{{run}}_a
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{a2}}"
jsonpath "$.items[1].id" == "{{a1}}"

GET {{host}}/feed
X-Viewer: fd{{run}}_x
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{v1}}"

# a feed of the lab 04 posts with their counters
GET {{host}}/feed
X-Viewer: fd{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items[0].author.username" == "fd{{run}}_a"
jsonpath "$.items[0].like_count" == 0
jsonpath "$.items[0].liked_by_me" == false
jsonpath "$.items[0].media" count == 1
jsonpath "$.next_cursor" == null

# pages
GET {{host}}/feed
X-Viewer: fd{{run}}_v
[Query]
limit: 2
HTTP 200
[Captures]
fc: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{a2}}"

GET {{host}}/feed
X-Viewer: fd{{run}}_v
[Query]
limit: 2
cursor: {{fc}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{a1}}"
jsonpath "$.next_cursor" == null

# c approves v: c's post shows up
POST {{host}}/users/fd{{run}}_c/follow-requests/fd{{run}}_v/approve
X-Viewer: fd{{run}}_c
HTTP 200

GET {{host}}/feed
X-Viewer: fd{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 5
jsonpath "$.items[0].id" == "{{a2}}"
jsonpath "$.items[1].id" == "{{v1}}"
jsonpath "$.items[2].id" == "{{c1}}"
jsonpath "$.items[3].id" == "{{b1}}"
jsonpath "$.items[4].id" == "{{a1}}"

# imported posts take their place by created_at; older than 30 days — not in the feed
POST {{host}}/users/fd{{run}}_a/posts
[Options]
delay: 3
{ "text": "29 days ago", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_29d}}" }
HTTP 201
[Captures]
old29: jsonpath "$.id"

POST {{host}}/users/fd{{run}}_a/posts
[Options]
delay: 3
{ "text": "31 days ago", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_31d}}" }
HTTP 201
[Captures]
old31: jsonpath "$.id"

POST {{host}}/users/fd{{run}}_b/posts
[Options]
delay: 3
{ "text": "7 days ago", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_7d}}" }
HTTP 201
[Captures]
old7: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: fd{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 7
jsonpath "$.items[0].id" == "{{a2}}"
jsonpath "$.items[1].id" == "{{v1}}"
jsonpath "$.items[2].id" == "{{c1}}"
jsonpath "$.items[3].id" == "{{b1}}"
jsonpath "$.items[4].id" == "{{a1}}"
jsonpath "$.items[5].id" == "{{old7}}"
jsonpath "$.items[6].id" == "{{old29}}"

# a viewer is required
GET {{host}}/feed
HTTP 401

GET {{host}}/feed
X-Viewer: nobody_{{run}}
HTTP 401

GET {{host}}/feed
X-Viewer: fd{{run}}_v
[Query]
limit: 0
HTTP 422

GET {{host}}/feed
X-Viewer: fd{{run}}_v
[Query]
limit: 51
HTTP 422

GET {{host}}/feed
X-Viewer: fd{{run}}_v
[Query]
cursor: broken
HTTP 422

