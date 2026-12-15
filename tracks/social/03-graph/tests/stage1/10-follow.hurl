# Following: public → following, private → requested; idempotent; who may remove a relation;
# the counters; X-Viewer rules (missing, unknown, deleted).

POST {{host}}/users
{ "username": "g{{run}}_a", "email": "g{{run}}_a@example.com", "password": "12345678", "display_name": "_A" }
HTTP 201

POST {{host}}/users
{ "username": "g{{run}}_b", "email": "g{{run}}_b@example.com", "password": "12345678", "display_name": "_B" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "g{{run}}_c", "email": "g{{run}}_c@example.com", "password": "12345678", "display_name": "_C" }
HTTP 201

PATCH {{host}}/users/g{{run}}_c
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "g{{run}}_d", "email": "g{{run}}_d@example.com", "password": "12345678", "display_name": "_D" }
HTTP 201
[Captures]
d_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "g{{run}}_e", "email": "g{{run}}_e@example.com", "password": "12345678", "display_name": "_E" }
HTTP 201
[Captures]
e_id: jsonpath "$.id"

GET {{host}}/users/g{{run}}_c
HTTP 200
[Asserts]
jsonpath "$.is_private" == true
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 0

GET {{host}}/users/g{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.is_private" == false

PATCH {{host}}/users/g{{run}}_a
{ "is_private": "yes" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.is_private" exists

# X-Viewer is case-insensitive
POST {{host}}/users/g{{run}}_b/followers
X-Viewer: G{{run}}_A
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

# the same follow again changes nothing
POST {{host}}/users/g{{run}}_b/followers
X-Viewer: g{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/g{{run}}_c/followers
X-Viewer: g{{run}}_a
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

# a pending request is not counted
POST {{host}}/users/g{{run}}_c/followers
X-Viewer: g{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.status" == "requested"

GET {{host}}/users/g{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 1
jsonpath "$.following_count" == 0

GET {{host}}/users/g{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 1

GET {{host}}/users/g{{run}}_c
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 0

# yourself, nobody, unknown targets
POST {{host}}/users/g{{run}}_a/followers
X-Viewer: g{{run}}_a
HTTP 422

POST {{host}}/users/g{{run}}_b/followers
HTTP 401
[Asserts]
jsonpath "$.error.code" == "unauthorized"

POST {{host}}/users/g{{run}}_b/followers
X-Viewer: nobody_{{run}}
HTTP 401

POST {{host}}/users/nobody_{{run}}/followers
X-Viewer: g{{run}}_a
HTTP 404

# an unknown viewer is a 401 on any endpoint, even one that does not need a viewer
GET {{host}}/countries/DE
X-Viewer: nobody_{{run}}
HTTP 401

# a deleted viewer cannot act
DELETE {{host}}/users/g{{run}}_d
HTTP 200

POST {{host}}/users/g{{run}}_b/followers
X-Viewer: g{{run}}_d
HTTP 401

GET {{host}}/users/g{{run}}_b
X-Viewer: g{{run}}_d
HTTP 401

# … and a deleted user cannot be followed
POST {{host}}/users/g{{run}}_d/followers
X-Viewer: g{{run}}_a
HTTP 404

# ── removing a relation ──
# the follower unfollows
DELETE {{host}}/users/g{{run}}_b/followers/g{{run}}_a
X-Viewer: g{{run}}_a
HTTP 204

DELETE {{host}}/users/g{{run}}_b/followers/g{{run}}_a
X-Viewer: g{{run}}_a
HTTP 404

GET {{host}}/users/g{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 0

GET {{host}}/users/g{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 0

# the target removes a follower; a third user may not
POST {{host}}/users/g{{run}}_b/followers
X-Viewer: g{{run}}_a
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

DELETE {{host}}/users/g{{run}}_b/followers/g{{run}}_a
X-Viewer: g{{run}}_c
HTTP 403
[Asserts]
jsonpath "$.error.code" == "forbidden"

DELETE {{host}}/users/g{{run}}_b/followers/g{{run}}_a
X-Viewer: g{{run}}_b
HTTP 204

GET {{host}}/users/g{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 0

# the follower cancels a request; a new follow is a new request
DELETE {{host}}/users/g{{run}}_c/followers/g{{run}}_a
X-Viewer: g{{run}}_a
HTTP 204

POST {{host}}/users/g{{run}}_c/followers
X-Viewer: g{{run}}_a
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

# ── deleted followers are not counted, and count again after restore ──
POST {{host}}/users/g{{run}}_b/followers
X-Viewer: g{{run}}_e
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

GET {{host}}/users/g{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 1
jsonpath "$.following_count" == 0

DELETE {{host}}/users/g{{run}}_e
HTTP 200

GET {{host}}/users/g{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 0

POST {{host}}/users/deleted/{{e_id}}/restore
HTTP 200

GET {{host}}/users/g{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 1
jsonpath "$.following_count" == 0

GET {{host}}/users/g{{run}}_e
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 1

# ── the other side: the followed account is deleted, and comes back ──
DELETE {{host}}/users/g{{run}}_b
HTTP 200

GET {{host}}/users/g{{run}}_e
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 0

GET {{host}}/users/g{{run}}_e/following
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

GET {{host}}/users/g{{run}}_e
HTTP 200
[Asserts]
jsonpath "$.following_count" == 1

GET {{host}}/users/g{{run}}_e/following
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "g{{run}}_b"
