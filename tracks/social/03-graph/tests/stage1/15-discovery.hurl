# Friends of friends: suggestions and "followed by people you follow".

POST {{host}}/users
{ "username": "s{{run}}_v", "email": "s{{run}}_v@example.com", "password": "12345678", "display_name": "_V" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_f1", "email": "s{{run}}_f1@example.com", "password": "12345678", "display_name": "F1" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_f2", "email": "s{{run}}_f2@example.com", "password": "12345678", "display_name": "F2" }
HTTP 201
[Captures]
f2_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "s{{run}}_f3", "email": "s{{run}}_f3@example.com", "password": "12345678", "display_name": "F3" }
HTTP 201
[Captures]
f3_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "s{{run}}_c1", "email": "s{{run}}_c1@example.com", "password": "12345678", "display_name": "C1" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_c2", "email": "s{{run}}_c2@example.com", "password": "12345678", "display_name": "C2" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_c3", "email": "s{{run}}_c3@example.com", "password": "12345678", "display_name": "C3" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_c4", "email": "s{{run}}_c4@example.com", "password": "12345678", "display_name": "C4" }
HTTP 201

PATCH {{host}}/users/s{{run}}_c4
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "s{{run}}_c5", "email": "s{{run}}_c5@example.com", "password": "12345678", "display_name": "C5" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_c6", "email": "s{{run}}_c6@example.com", "password": "12345678", "display_name": "C6" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_c7", "email": "s{{run}}_c7@example.com", "password": "12345678", "display_name": "C7" }
HTTP 201
[Captures]
c7_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "s{{run}}_c8", "email": "s{{run}}_c8@example.com", "password": "12345678", "display_name": "C8" }
HTTP 201

PATCH {{host}}/users/s{{run}}_c8
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "s{{run}}_c9", "email": "s{{run}}_c9@example.com", "password": "12345678", "display_name": "C9" }
HTTP 201

# v follows f1, f2, f3
POST {{host}}/users/s{{run}}_f1/followers
X-Viewer: s{{run}}_v
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_f2/followers
X-Viewer: s{{run}}_v
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_f3/followers
X-Viewer: s{{run}}_v
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

# c1 ← f1, f2, f3; c2 ← f1, f2; c3 ← f1; c4 (private, approved) ← f3
POST {{host}}/users/s{{run}}_c1/followers
X-Viewer: s{{run}}_f1
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c1/followers
X-Viewer: s{{run}}_f2
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c1/followers
X-Viewer: s{{run}}_f3
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c2/followers
X-Viewer: s{{run}}_f1
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c2/followers
X-Viewer: s{{run}}_f2
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c3/followers
X-Viewer: s{{run}}_f1
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c4/followers
X-Viewer: s{{run}}_f3
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/s{{run}}_c4/follow-requests/s{{run}}_f3/approve
X-Viewer: s{{run}}_c4
HTTP 200

# not suggested: v itself, f1 (v follows it), c5 (v follows it), c6 (blocked v), c9 (v blocked it), c7 (deleted),
# c8 (f3 only requested)
POST {{host}}/users/s{{run}}_v/followers
X-Viewer: s{{run}}_f1
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_f1/followers
X-Viewer: s{{run}}_f2
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c5/followers
X-Viewer: s{{run}}_f3
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c5/followers
X-Viewer: s{{run}}_v
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

POST {{host}}/users/s{{run}}_c6/followers
X-Viewer: s{{run}}_f1
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

PUT {{host}}/users/s{{run}}_c6/blocks/s{{run}}_v
X-Viewer: s{{run}}_c6
HTTP 204

POST {{host}}/users/s{{run}}_c9/followers
X-Viewer: s{{run}}_f2
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

PUT {{host}}/users/s{{run}}_v/blocks/s{{run}}_c9
X-Viewer: s{{run}}_v
HTTP 204

POST {{host}}/users/s{{run}}_c7/followers
X-Viewer: s{{run}}_f2
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

DELETE {{host}}/users/s{{run}}_c7
HTTP 200

POST {{host}}/users/s{{run}}_c8/followers
X-Viewer: s{{run}}_f3
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

# most mutual first, then by username
GET {{host}}/users/s{{run}}_v/suggestions
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].username" == "s{{run}}_c1"
jsonpath "$.items[1].username" == "s{{run}}_c2"
jsonpath "$.items[2].username" == "s{{run}}_c3"
jsonpath "$.items[3].username" == "s{{run}}_c4"
jsonpath "$.items[0].mutual" == 3
jsonpath "$.items[1].mutual" == 2
jsonpath "$.items[2].mutual" == 1
jsonpath "$.items[3].mutual" == 1

GET {{host}}/users/s{{run}}_v/suggestions
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items[0].display_name" == "C1"

GET {{host}}/users/s{{run}}_v/suggestions
X-Viewer: s{{run}}_v
[Query]
limit: 2
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "s{{run}}_c1"
jsonpath "$.items[1].username" == "s{{run}}_c2"
jsonpath "$.items[0].mutual" == 3
jsonpath "$.items[1].mutual" == 2

# a deleted followee does not count
DELETE {{host}}/users/s{{run}}_f3
HTTP 200

GET {{host}}/users/s{{run}}_v/suggestions
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "s{{run}}_c1"
jsonpath "$.items[1].username" == "s{{run}}_c2"
jsonpath "$.items[2].username" == "s{{run}}_c3"
jsonpath "$.items[0].mutual" == 2
jsonpath "$.items[1].mutual" == 2
jsonpath "$.items[2].mutual" == 1

POST {{host}}/users/deleted/{{f3_id}}/restore
HTTP 200

# following a suggestion removes it
POST {{host}}/users/s{{run}}_c3/followers
X-Viewer: s{{run}}_v
HTTP 201
[Asserts]
jsonpath "$.status" == "following"

GET {{host}}/users/s{{run}}_v/suggestions
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "s{{run}}_c1"
jsonpath "$.items[1].username" == "s{{run}}_c2"
jsonpath "$.items[2].username" == "s{{run}}_c4"
jsonpath "$.items[0].mutual" == 3
jsonpath "$.items[1].mutual" == 2
jsonpath "$.items[2].mutual" == 1

# … and so does a pending request
POST {{host}}/users/s{{run}}_c4/followers
X-Viewer: s{{run}}_v
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

GET {{host}}/users/s{{run}}_v/suggestions
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "s{{run}}_c1"
jsonpath "$.items[1].username" == "s{{run}}_c2"
jsonpath "$.items[0].mutual" == 3
jsonpath "$.items[1].mutual" == 2

GET {{host}}/users/s{{run}}_v/suggestions
X-Viewer: s{{run}}_f1
HTTP 403

GET {{host}}/users/s{{run}}_v/suggestions
HTTP 401

GET {{host}}/users/s{{run}}_v/suggestions
X-Viewer: s{{run}}_v
[Query]
limit: 0
HTTP 422

# ── relationship ──
GET {{host}}/users/s{{run}}_c1/relationship
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.following" == "none"
jsonpath "$.followed_by" == "none"
jsonpath "$.blocking" == false
jsonpath "$.followed_by_following.count" == 3
jsonpath "$.followed_by_following.sample[0]" == "s{{run}}_f1"
jsonpath "$.followed_by_following.sample[2]" == "s{{run}}_f3"

GET {{host}}/users/s{{run}}_f1/relationship
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.following" == "following"
jsonpath "$.followed_by" == "following"
jsonpath "$.followed_by_following.count" == 1
jsonpath "$.followed_by_following.sample[0]" == "s{{run}}_f2"

GET {{host}}/users/s{{run}}_c8/relationship
X-Viewer: s{{run}}_f3
HTTP 200
[Asserts]
jsonpath "$.following" == "requested"

GET {{host}}/users/s{{run}}_f3/relationship
X-Viewer: s{{run}}_c8
HTTP 200
[Asserts]
jsonpath "$.followed_by" == "requested"
jsonpath "$.following" == "none"

# a request is not a follow on the second hop either
GET {{host}}/users/s{{run}}_c8/relationship
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.followed_by_following.count" == 0
jsonpath "$.followed_by_following.sample" count == 0

# a deleted followee is not in the sample
DELETE {{host}}/users/s{{run}}_f2
HTTP 200

GET {{host}}/users/s{{run}}_c1/relationship
X-Viewer: s{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.followed_by_following.count" == 2
jsonpath "$.followed_by_following.sample[1]" == "s{{run}}_f3"

POST {{host}}/users/deleted/{{f2_id}}/restore
HTTP 200

GET {{host}}/users/s{{run}}_v/relationship
X-Viewer: s{{run}}_v
HTTP 422

GET {{host}}/users/s{{run}}_c6/relationship
X-Viewer: s{{run}}_v
HTTP 404

GET {{host}}/users/s{{run}}_c1/relationship
HTTP 401

