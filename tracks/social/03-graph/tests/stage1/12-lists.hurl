# Followers and following lists: order, cursor, deleted users, private accounts, requests are not followers.

POST {{host}}/users
{ "username": "l{{run}}_t", "email": "l{{run}}_t@example.com", "password": "12345678", "display_name": "_T" }
HTTP 201

POST {{host}}/users
{ "username": "l{{run}}_f1", "email": "l{{run}}_f1@example.com", "password": "12345678", "display_name": "F1" }
HTTP 201

POST {{host}}/users
{ "username": "l{{run}}_f2", "email": "l{{run}}_f2@example.com", "password": "12345678", "display_name": "F2" }
HTTP 201
[Captures]
f2_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "l{{run}}_f3", "email": "l{{run}}_f3@example.com", "password": "12345678", "display_name": "F3" }
HTTP 201

POST {{host}}/users
{ "username": "l{{run}}_q", "email": "l{{run}}_q@example.com", "password": "12345678", "display_name": "_Q" }
HTTP 201

PATCH {{host}}/users/l{{run}}_q
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "l{{run}}_q1", "email": "l{{run}}_q1@example.com", "password": "12345678", "display_name": "Q1" }
HTTP 201

POST {{host}}/users
{ "username": "l{{run}}_q2", "email": "l{{run}}_q2@example.com", "password": "12345678", "display_name": "Q2" }
HTTP 201

POST {{host}}/users
{ "username": "l{{run}}_o", "email": "l{{run}}_o@example.com", "password": "12345678", "display_name": "_O" }
HTTP 201

POST {{host}}/users/l{{run}}_t/followers
X-Viewer: l{{run}}_f1
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/l{{run}}_t/followers
X-Viewer: l{{run}}_f2
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/l{{run}}_t/followers
X-Viewer: l{{run}}_f3
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

# most recent follow first; a public list is open to anyone
GET {{host}}/users/l{{run}}_t/followers
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "l{{run}}_f3"
jsonpath "$.items[1].username" == "l{{run}}_f2"
jsonpath "$.items[2].username" == "l{{run}}_f1"

GET {{host}}/users/l{{run}}_t/followers
HTTP 200
[Asserts]
jsonpath "$.items[0].followed_at" isString
jsonpath "$.items[0].display_name" == "F3"
jsonpath "$.next_cursor" == null

GET {{host}}/users/l{{run}}_t/followers
[Query]
limit: 2
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/users/l{{run}}_t/followers
[Query]
limit: 2
cursor: {{next}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "l{{run}}_f1"

GET {{host}}/users/l{{run}}_f1/following
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "l{{run}}_t"

# a deleted follower is not listed, and is back after restore
DELETE {{host}}/users/l{{run}}_f2
HTTP 200

GET {{host}}/users/l{{run}}_t/followers
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "l{{run}}_f3"
jsonpath "$.items[1].username" == "l{{run}}_f1"

POST {{host}}/users/deleted/{{f2_id}}/restore
HTTP 200

GET {{host}}/users/l{{run}}_t/followers
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "l{{run}}_f3"
jsonpath "$.items[1].username" == "l{{run}}_f2"
jsonpath "$.items[2].username" == "l{{run}}_f1"

# ── a private account ──
POST {{host}}/users/l{{run}}_q/followers
X-Viewer: l{{run}}_q1
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/l{{run}}_q/follow-requests/l{{run}}_q1/approve
X-Viewer: l{{run}}_q
HTTP 200

POST {{host}}/users/l{{run}}_q/followers
X-Viewer: l{{run}}_q2
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

# closed to anonymous and to outsiders (403 private), open to the account and its followers;
# a pending request is not a follower
GET {{host}}/users/l{{run}}_q/followers
HTTP 403
[Asserts]
jsonpath "$.error.code" == "private"

GET {{host}}/users/l{{run}}_q/followers
X-Viewer: l{{run}}_o
HTTP 403

GET {{host}}/users/l{{run}}_q/followers
X-Viewer: l{{run}}_q2
HTTP 403

GET {{host}}/users/l{{run}}_q/followers
X-Viewer: l{{run}}_q1
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "l{{run}}_q1"

GET {{host}}/users/l{{run}}_q/followers
X-Viewer: l{{run}}_q
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "l{{run}}_q1"

GET {{host}}/users/l{{run}}_q/following
HTTP 403

GET {{host}}/users/l{{run}}_q/following
X-Viewer: l{{run}}_q1
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# the follower's own list is public
GET {{host}}/users/l{{run}}_q1/following
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "l{{run}}_q"

# ── validation ──
GET {{host}}/users/l{{run}}_t/followers
[Query]
limit: 0
HTTP 422

GET {{host}}/users/l{{run}}_t/following
[Query]
cursor: not-a-cursor
HTTP 422

GET {{host}}/users/nobody_{{run}}/followers
HTTP 404

