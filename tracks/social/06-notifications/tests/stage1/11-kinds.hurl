# Comments, replies, follows and follow requests.

POST {{host}}/users
{ "username": "nk{{run}}_r", "email": "nk{{run}}_r@example.com", "password": "12345678", "display_name": "R" }
HTTP 201

POST {{host}}/users
{ "username": "nk{{run}}_q", "email": "nk{{run}}_q@example.com", "password": "12345678", "display_name": "Q" }
HTTP 201

POST {{host}}/users
{ "username": "nk{{run}}_a", "email": "nk{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "nk{{run}}_b", "email": "nk{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "nk{{run}}_pv", "email": "nk{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201

PATCH {{host}}/users/nk{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users/nk{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

# comments on r's post: one group per post
POST {{host}}/posts/{{p}}/comments
X-Viewer: nk{{run}}_a
[Options]
delay: 3
{ "text": "hi" }
HTTP 201
[Captures]
ca: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: nk{{run}}_b
[Options]
delay: 3
{ "text": "hi" }
HTTP 201
[Captures]
cb: jsonpath "$.id"

GET {{host}}/notifications
X-Viewer: nk{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "comment"
jsonpath "$.items[0].actor_count" == 2
jsonpath "$.items[0].actors" count == 2
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_b"
jsonpath "$.items[0].actors[1].username" == "nk{{run}}_a"
jsonpath "$.items[0].post_id" == "{{p}}"

# a reply to q's comment: q gets a `reply` (a group of its own); r gets a comment
POST {{host}}/posts/{{p}}/comments
X-Viewer: nk{{run}}_q
[Options]
delay: 3
{ "text": "hi" }
HTTP 201
[Captures]
cq: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: nk{{run}}_a
[Options]
delay: 3
{ "text": "hi", "reply_to_id": "{{cq}}" }
HTTP 201
[Captures]
ra: jsonpath "$.id"

GET {{host}}/notifications
X-Viewer: nk{{run}}_q
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "reply"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_a"
jsonpath "$.items[0].comment_id" == "{{ra}}"
jsonpath "$.items[0].post_id" == "{{p}}"

GET {{host}}/notifications
X-Viewer: nk{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "comment"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_a"
jsonpath "$.items[0].actors[1].username" == "nk{{run}}_q"
jsonpath "$.items[0].actors[2].username" == "nk{{run}}_b"

# replies are never grouped; the post's author replying notifies q, not r
POST {{host}}/posts/{{p}}/comments
X-Viewer: nk{{run}}_b
[Options]
delay: 3
{ "text": "hi", "reply_to_id": "{{cq}}" }
HTTP 201
[Captures]
rb: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: nk{{run}}_r
[Options]
delay: 3
{ "text": "hi", "reply_to_id": "{{cq}}" }
HTTP 201
[Captures]
rr: jsonpath "$.id"

GET {{host}}/notifications
X-Viewer: nk{{run}}_q
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].type" == "reply"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_r"
jsonpath "$.items[1].type" == "reply"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nk{{run}}_b"
jsonpath "$.items[2].type" == "reply"
jsonpath "$.items[2].actor_count" == 1
jsonpath "$.items[2].actors" count == 1
jsonpath "$.items[2].actors[0].username" == "nk{{run}}_a"

GET {{host}}/notifications
X-Viewer: nk{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "comment"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_b"
jsonpath "$.items[0].actors[1].username" == "nk{{run}}_a"
jsonpath "$.items[0].actors[2].username" == "nk{{run}}_q"

# a reply to r's own comment is a `comment` for r (the post's author), not a reply
POST {{host}}/posts/{{p}}/comments
X-Viewer: nk{{run}}_r
[Options]
delay: 3
{ "text": "hi" }
HTTP 201
[Captures]
cr: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: nk{{run}}_q
[Options]
delay: 3
{ "text": "hi", "reply_to_id": "{{cr}}" }
HTTP 201
[Captures]
rq: jsonpath "$.id"

GET {{host}}/notifications
X-Viewer: nk{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "comment"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_q"
jsonpath "$.items[0].actors[1].username" == "nk{{run}}_b"
jsonpath "$.items[0].actors[2].username" == "nk{{run}}_a"

# a deleted comment leaves the group only if it was the actor's last one: a still has a reply
DELETE {{host}}/comments/{{ca}}
X-Viewer: nk{{run}}_a
HTTP 204

GET {{host}}/notifications
X-Viewer: nk{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "comment"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_q"
jsonpath "$.items[0].actors[1].username" == "nk{{run}}_b"
jsonpath "$.items[0].actors[2].username" == "nk{{run}}_a"

DELETE {{host}}/comments/{{ra}}
X-Viewer: nk{{run}}_a
HTTP 204

GET {{host}}/notifications
X-Viewer: nk{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "comment"
jsonpath "$.items[0].actor_count" == 2
jsonpath "$.items[0].actors" count == 2
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_q"
jsonpath "$.items[0].actors[1].username" == "nk{{run}}_b"

GET {{host}}/notifications
X-Viewer: nk{{run}}_q
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "reply"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_r"
jsonpath "$.items[1].type" == "reply"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nk{{run}}_b"

# follows: one group
POST {{host}}/users/nk{{run}}_r/followers
X-Viewer: nk{{run}}_a
[Options]
delay: 3
HTTP 201

POST {{host}}/users/nk{{run}}_r/followers
X-Viewer: nk{{run}}_b
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications
X-Viewer: nk{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "follow"
jsonpath "$.items[0].actor_count" == 2
jsonpath "$.items[0].actors" count == 2
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_b"
jsonpath "$.items[0].actors[1].username" == "nk{{run}}_a"
jsonpath "$.items[1].type" == "comment"
jsonpath "$.items[1].actor_count" == 2
jsonpath "$.items[1].actors" count == 2
jsonpath "$.items[1].actors[0].username" == "nk{{run}}_q"
jsonpath "$.items[1].actors[1].username" == "nk{{run}}_b"
jsonpath "$.items[0].post_id" == null

DELETE {{host}}/users/nk{{run}}_r/followers/nk{{run}}_a
X-Viewer: nk{{run}}_a
HTTP 204

GET {{host}}/notifications
X-Viewer: nk{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "follow"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_b"
jsonpath "$.items[1].type" == "comment"
jsonpath "$.items[1].actor_count" == 2
jsonpath "$.items[1].actors" count == 2
jsonpath "$.items[1].actors[0].username" == "nk{{run}}_q"
jsonpath "$.items[1].actors[1].username" == "nk{{run}}_b"

# requests to a private account; approving or declining removes the request, and notifies nobody
POST {{host}}/users/nk{{run}}_pv/followers
X-Viewer: nk{{run}}_a
[Options]
delay: 3
HTTP 202

POST {{host}}/users/nk{{run}}_pv/followers
X-Viewer: nk{{run}}_b
[Options]
delay: 3
HTTP 202

POST {{host}}/users/nk{{run}}_pv/followers
X-Viewer: nk{{run}}_q
[Options]
delay: 3
HTTP 202

GET {{host}}/notifications
X-Viewer: nk{{run}}_pv
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "follow_request"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_q"
jsonpath "$.items[0].actors[1].username" == "nk{{run}}_b"
jsonpath "$.items[0].actors[2].username" == "nk{{run}}_a"

POST {{host}}/users/nk{{run}}_pv/follow-requests/nk{{run}}_a/approve
X-Viewer: nk{{run}}_pv
HTTP 200

POST {{host}}/users/nk{{run}}_pv/follow-requests/nk{{run}}_b/decline
X-Viewer: nk{{run}}_pv
HTTP 204

GET {{host}}/notifications
X-Viewer: nk{{run}}_pv
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "follow_request"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nk{{run}}_q"

DELETE {{host}}/users/nk{{run}}_pv/followers/nk{{run}}_q
X-Viewer: nk{{run}}_q
HTTP 204

GET {{host}}/notifications
X-Viewer: nk{{run}}_pv
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

