# Follow requests to a private account: list, approve, decline; private → public approves everything.

POST {{host}}/users
{ "username": "q{{run}}_p", "email": "q{{run}}_p@example.com", "password": "12345678", "display_name": "_P" }
HTTP 201

PATCH {{host}}/users/q{{run}}_p
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "q{{run}}_r1", "email": "q{{run}}_r1@example.com", "password": "12345678", "display_name": "R1" }
HTTP 201

POST {{host}}/users
{ "username": "q{{run}}_r2", "email": "q{{run}}_r2@example.com", "password": "12345678", "display_name": "R2" }
HTTP 201

POST {{host}}/users
{ "username": "q{{run}}_r3", "email": "q{{run}}_r3@example.com", "password": "12345678", "display_name": "R3" }
HTTP 201

POST {{host}}/users
{ "username": "q{{run}}_x", "email": "q{{run}}_x@example.com", "password": "12345678", "display_name": "_X" }
HTTP 201
[Captures]
x_id: jsonpath "$.id"

POST {{host}}/users/q{{run}}_p/followers
X-Viewer: q{{run}}_r1
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/q{{run}}_p/followers
X-Viewer: q{{run}}_r2
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/q{{run}}_p/followers
X-Viewer: q{{run}}_r3
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

# only the account itself sees its requests; newest first
GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "q{{run}}_r3"
jsonpath "$.items[1].username" == "q{{run}}_r2"
jsonpath "$.items[2].username" == "q{{run}}_r1"

GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.items[0].requested_at" isString
jsonpath "$.items[0].display_name" == "R3"

GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_r1
HTTP 403

GET {{host}}/users/q{{run}}_p/follow-requests
HTTP 401

GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_p
[Query]
limit: 2
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_p
[Query]
limit: 2
cursor: {{next}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "q{{run}}_r1"

# approve
POST {{host}}/users/q{{run}}_p/follow-requests/q{{run}}_r1/approve
X-Viewer: q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/q{{run}}_p/follow-requests/q{{run}}_r1/approve
X-Viewer: q{{run}}_p
HTTP 404

POST {{host}}/users/q{{run}}_p/follow-requests/q{{run}}_r2/approve
X-Viewer: q{{run}}_r2
HTTP 403

GET {{host}}/users/q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 1
jsonpath "$.following_count" == 0

GET {{host}}/users/q{{run}}_r1
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 0
jsonpath "$.following_count" == 1

# decline: the request disappears, a new one is possible
POST {{host}}/users/q{{run}}_p/follow-requests/q{{run}}_r2/decline
X-Viewer: q{{run}}_p
HTTP 204

POST {{host}}/users/q{{run}}_p/follow-requests/q{{run}}_r2/decline
X-Viewer: q{{run}}_p
HTTP 404

GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "q{{run}}_r3"

POST {{host}}/users/q{{run}}_p/followers
X-Viewer: q{{run}}_r2
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

# private → public: every pending request becomes a follow
PATCH {{host}}/users/q{{run}}_p
{ "is_private": false }
HTTP 200

GET {{host}}/users/q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 3
jsonpath "$.following_count" == 0

GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# r2 and r3 may now share followed_at: ties go by username desc, and the cursor must not lose or repeat anyone
GET {{host}}/users/q{{run}}_p/followers
[Query]
limit: 1
HTTP 200
[Captures]
c1: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items[0].username" == "q{{run}}_r3"

GET {{host}}/users/q{{run}}_p/followers
[Query]
limit: 1
cursor: {{c1}}
HTTP 200
[Captures]
c2: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items[0].username" == "q{{run}}_r2"

GET {{host}}/users/q{{run}}_p/followers
[Query]
limit: 1
cursor: {{c2}}
HTTP 200
[Asserts]
jsonpath "$.items[0].username" == "q{{run}}_r1"
jsonpath "$.next_cursor" == null

# public → private: the followers stay, new follows are requests again
PATCH {{host}}/users/q{{run}}_p
{ "is_private": true }
HTTP 200

GET {{host}}/users/q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.followers_count" == 3
jsonpath "$.following_count" == 0

POST {{host}}/users/q{{run}}_p/followers
X-Viewer: q{{run}}_x
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

# a deleted requester is not listed
DELETE {{host}}/users/q{{run}}_x
HTTP 200

GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

POST {{host}}/users/deleted/{{x_id}}/restore
HTTP 200

GET {{host}}/users/q{{run}}_p/follow-requests
X-Viewer: q{{run}}_p
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "q{{run}}_x"

