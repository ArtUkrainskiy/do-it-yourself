# Blocks: they cut follows and requests both ways, hide the blocker from the blocked, are not undone by unblocking.

POST {{host}}/users
{ "username": "k{{run}}_a", "email": "k{{run}}_a@example.com", "password": "12345678", "display_name": "_A" }
HTTP 201

POST {{host}}/users
{ "username": "k{{run}}_b", "email": "k{{run}}_b@example.com", "password": "12345678", "display_name": "_B" }
HTTP 201

POST {{host}}/users
{ "username": "k{{run}}_c", "email": "k{{run}}_c@example.com", "password": "12345678", "display_name": "_C" }
HTTP 201

PATCH {{host}}/users/k{{run}}_c
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "k{{run}}_z", "email": "k{{run}}_z@example.com", "password": "12345678", "display_name": "_Z" }
HTTP 201

POST {{host}}/users/k{{run}}_b/followers
X-Viewer: k{{run}}_a
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/k{{run}}_a/followers
X-Viewer: k{{run}}_b
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/k{{run}}_c/followers
X-Viewer: k{{run}}_a
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

GET {{host}}/users/k{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 1
jsonpath "$.following_count" == 1

# b blocks a (twice: idempotent)
PUT {{host}}/users/k{{run}}_b/blocks/k{{run}}_a
X-Viewer: k{{run}}_b
HTTP 204

PUT {{host}}/users/k{{run}}_b/blocks/k{{run}}_a
X-Viewer: k{{run}}_b
HTTP 204

# follows are gone in both directions
GET {{host}}/users/k{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 0

GET {{host}}/users/k{{run}}_a/following
X-Viewer: k{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# for a, b no longer exists
GET {{host}}/users/k{{run}}_b
X-Viewer: k{{run}}_a
HTTP 404

GET {{host}}/users/k{{run}}_b/posts
X-Viewer: k{{run}}_a
HTTP 404

GET {{host}}/users/k{{run}}_b/followers
X-Viewer: k{{run}}_a
HTTP 404

POST {{host}}/users/k{{run}}_b/followers
X-Viewer: k{{run}}_a
HTTP 404

GET {{host}}/users/k{{run}}_b/relationship
X-Viewer: k{{run}}_a
HTTP 404

# … nor in other people's lists, while counters ignore blocks
POST {{host}}/users/k{{run}}_z/followers
X-Viewer: k{{run}}_b
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

GET {{host}}/users/k{{run}}_z/followers
X-Viewer: k{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/users/k{{run}}_z/followers
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "k{{run}}_b"

GET {{host}}/users/k{{run}}_z
X-Viewer: k{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 1
jsonpath "$.following_count" == 0

# … but it does for everyone else
GET {{host}}/users/k{{run}}_b
HTTP 200

GET {{host}}/users/k{{run}}_b
X-Viewer: k{{run}}_z
HTTP 200

# b still sees a, and must unblock before following
GET {{host}}/users/k{{run}}_a
X-Viewer: k{{run}}_b
HTTP 200

POST {{host}}/users/k{{run}}_a/followers
X-Viewer: k{{run}}_b
HTTP 409
[Asserts]
jsonpath "$.error.code" == "blocked"

GET {{host}}/users/k{{run}}_a/relationship
X-Viewer: k{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.blocking" == true
jsonpath "$.following" == "none"
jsonpath "$.followed_by" == "none"

# the block list belongs to the blocker
GET {{host}}/users/k{{run}}_b/blocks
X-Viewer: k{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "k{{run}}_a"

GET {{host}}/users/k{{run}}_b/blocks
X-Viewer: k{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.items[0].blocked_at" isString

GET {{host}}/users/k{{run}}_b/blocks
X-Viewer: k{{run}}_z
HTTP 403

# … and for a, b does not exist here either: a 403 would tell a that b is there
GET {{host}}/users/k{{run}}_b/blocks
X-Viewer: k{{run}}_a
HTTP 404

GET {{host}}/users/k{{run}}_b/blocks
HTTP 401

# a block also removes a pending request
PUT {{host}}/users/k{{run}}_c/blocks/k{{run}}_a
X-Viewer: k{{run}}_c
HTTP 204

GET {{host}}/users/k{{run}}_c/follow-requests
X-Viewer: k{{run}}_c
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# you can block someone who has blocked you
PUT {{host}}/users/k{{run}}_a/blocks/k{{run}}_b
X-Viewer: k{{run}}_a
HTTP 204

# unblock (a has blocked b too: that does not stop b from unblocking a); the follows do not come back
DELETE {{host}}/users/k{{run}}_b/blocks/k{{run}}_a
X-Viewer: k{{run}}_b
HTTP 204

DELETE {{host}}/users/k{{run}}_b/blocks/k{{run}}_a
X-Viewer: k{{run}}_b
HTTP 404

GET {{host}}/users/k{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 1

GET {{host}}/users/k{{run}}_b/blocks
X-Viewer: k{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# a still blocks b, so now b cannot see a
GET {{host}}/users/k{{run}}_a
X-Viewer: k{{run}}_b
HTTP 404

# ── rules ──
PUT {{host}}/users/k{{run}}_z/blocks/k{{run}}_z
X-Viewer: k{{run}}_z
HTTP 422

PUT {{host}}/users/k{{run}}_b/blocks/k{{run}}_z
X-Viewer: k{{run}}_a
HTTP 403

PUT {{host}}/users/k{{run}}_z/blocks/nobody_{{run}}
X-Viewer: k{{run}}_z
HTTP 404

PUT {{host}}/users/k{{run}}_z/blocks/k{{run}}_a
HTTP 401

