# "Followers you know": followers of an account whom the viewer follows, with the rules of the followers list.

POST {{host}}/users
{ "username": "n{{run}}_v", "email": "n{{run}}_v@example.com", "password": "12345678", "display_name": "_V" }
HTTP 201

POST {{host}}/users
{ "username": "n{{run}}_t", "email": "n{{run}}_t@example.com", "password": "12345678", "display_name": "_T" }
HTTP 201

POST {{host}}/users
{ "username": "n{{run}}_a", "email": "n{{run}}_a@example.com", "password": "12345678", "display_name": "_A" }
HTTP 201

POST {{host}}/users
{ "username": "n{{run}}_b", "email": "n{{run}}_b@example.com", "password": "12345678", "display_name": "_B" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "n{{run}}_c", "email": "n{{run}}_c@example.com", "password": "12345678", "display_name": "_C" }
HTTP 201

POST {{host}}/users
{ "username": "n{{run}}_d", "email": "n{{run}}_d@example.com", "password": "12345678", "display_name": "_D" }
HTTP 201

POST {{host}}/users
{ "username": "n{{run}}_e", "email": "n{{run}}_e@example.com", "password": "12345678", "display_name": "_E" }
HTTP 201

PATCH {{host}}/users/n{{run}}_e
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "n{{run}}_p", "email": "n{{run}}_p@example.com", "password": "12345678", "display_name": "_P" }
HTTP 201

PATCH {{host}}/users/n{{run}}_p
{ "is_private": true }
HTTP 200

# v follows a, b, c and has only requested e; a, b, c, d, e follow t
POST {{host}}/users/n{{run}}_a/followers
X-Viewer: n{{run}}_v
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/n{{run}}_b/followers
X-Viewer: n{{run}}_v
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/n{{run}}_c/followers
X-Viewer: n{{run}}_v
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/n{{run}}_e/followers
X-Viewer: n{{run}}_v
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/n{{run}}_t/followers
X-Viewer: n{{run}}_a
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/n{{run}}_t/followers
X-Viewer: n{{run}}_b
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/n{{run}}_t/followers
X-Viewer: n{{run}}_c
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/n{{run}}_t/followers
X-Viewer: n{{run}}_d
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/n{{run}}_t/followers
X-Viewer: n{{run}}_e
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

# d is not followed by v; e is only requested; newest follow of t first
GET {{host}}/users/n{{run}}_t/known-followers
X-Viewer: n{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "n{{run}}_c"
jsonpath "$.items[1].username" == "n{{run}}_b"
jsonpath "$.items[2].username" == "n{{run}}_a"

GET {{host}}/users/n{{run}}_t/known-followers
X-Viewer: n{{run}}_v
[Query]
limit: 2
HTTP 200
[Captures]
kc: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].followed_at" isString

GET {{host}}/users/n{{run}}_t/known-followers
X-Viewer: n{{run}}_v
[Query]
limit: 2
cursor: {{kc}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "n{{run}}_a"
jsonpath "$.next_cursor" == null

# it depends on who asks: t follows nobody
GET {{host}}/users/n{{run}}_t/known-followers
X-Viewer: n{{run}}_t
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# a deleted follower is not listed, and is back after restore
DELETE {{host}}/users/n{{run}}_b
HTTP 200

GET {{host}}/users/n{{run}}_t/known-followers
X-Viewer: n{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "n{{run}}_c"
jsonpath "$.items[1].username" == "n{{run}}_a"

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

GET {{host}}/users/n{{run}}_t/known-followers
X-Viewer: n{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "n{{run}}_c"
jsonpath "$.items[1].username" == "n{{run}}_b"
jsonpath "$.items[2].username" == "n{{run}}_a"

# a private account: closed until v follows it
POST {{host}}/users/n{{run}}_p/followers
X-Viewer: n{{run}}_a
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/n{{run}}_p/follow-requests/n{{run}}_a/approve
X-Viewer: n{{run}}_p
HTTP 200

POST {{host}}/users/n{{run}}_p/followers
X-Viewer: n{{run}}_c
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/n{{run}}_p/follow-requests/n{{run}}_c/approve
X-Viewer: n{{run}}_p
HTTP 200

GET {{host}}/users/n{{run}}_p/known-followers
X-Viewer: n{{run}}_v
HTTP 403
[Asserts]
jsonpath "$.error.code" == "private"

POST {{host}}/users/n{{run}}_p/followers
X-Viewer: n{{run}}_v
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/n{{run}}_p/follow-requests/n{{run}}_v/approve
X-Viewer: n{{run}}_p
HTTP 200

GET {{host}}/users/n{{run}}_p/known-followers
X-Viewer: n{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "n{{run}}_c"
jsonpath "$.items[1].username" == "n{{run}}_a"

# rules
GET {{host}}/users/n{{run}}_t/known-followers
HTTP 401

GET {{host}}/users/nobody_{{run}}/known-followers
X-Viewer: n{{run}}_v
HTTP 404

GET {{host}}/users/n{{run}}_t/known-followers
X-Viewer: n{{run}}_v
[Query]
limit: 0
HTTP 422

# t blocks v: t is hidden from v
PUT {{host}}/users/n{{run}}_t/blocks/n{{run}}_v
X-Viewer: n{{run}}_t
HTTP 204

GET {{host}}/users/n{{run}}_t/known-followers
X-Viewer: n{{run}}_v
HTTP 404

