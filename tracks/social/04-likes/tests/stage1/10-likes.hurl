# Likes: idempotent like and unlike, the counters and liked_by_me in every post response, visibility.

POST {{host}}/users
{ "username": "lk{{run}}_a", "email": "lk{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "lk{{run}}_b", "email": "lk{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "lk{{run}}_c", "email": "lk{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201
[Captures]
c_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "lk{{run}}_pv", "email": "lk{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201

PATCH {{host}}/users/lk{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "lk{{run}}_out", "email": "lk{{run}}_out@example.com", "password": "12345678", "display_name": "OUT" }
HTTP 201

POST {{host}}/users
{ "username": "lk{{run}}_fol", "email": "lk{{run}}_fol@example.com", "password": "12345678", "display_name": "FOL" }
HTTP 201

POST {{host}}/users/lk{{run}}_a/posts
{ "text": "likes #lk{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/users/lk{{run}}_pv/posts
{ "text": "private post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
q: jsonpath "$.id"

# a new post: no likes, no comments
GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 0
jsonpath "$.liked_by_me" == false

# like: 201, the response is the post with the new counter; again: 200, nothing changes
POST {{host}}/posts/{{p}}/likes
X-Viewer: lk{{run}}_b
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true
jsonpath "$.like_count" == 1

POST {{host}}/posts/{{p}}/likes
X-Viewer: lk{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.liked_by_me" == true
jsonpath "$.like_count" == 1

POST {{host}}/posts/{{p}}/likes
X-Viewer: lk{{run}}_c
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true
jsonpath "$.like_count" == 2

# liked_by_me depends on the viewer; anonymous → false
GET {{host}}/posts/{{p}}
X-Viewer: lk{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2
jsonpath "$.comment_count" == 0
jsonpath "$.liked_by_me" == true

GET {{host}}/posts/{{p}}
X-Viewer: lk{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2
jsonpath "$.comment_count" == 0
jsonpath "$.liked_by_me" == false

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2
jsonpath "$.comment_count" == 0
jsonpath "$.liked_by_me" == false

# every post endpoint of labs 02-03 carries the counters
GET {{host}}/users/lk{{run}}_a/posts
X-Viewer: lk{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.items[0].like_count" == 2
jsonpath "$.items[0].comment_count" == 0
jsonpath "$.items[0].liked_by_me" == true

GET {{host}}/hashtags/lk{{run}}/posts
X-Viewer: lk{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.items[0].like_count" == 2
jsonpath "$.items[0].comment_count" == 0
jsonpath "$.items[0].liked_by_me" == true

GET {{host}}/posts
X-Viewer: lk{{run}}_b
[Query]
tags: lk{{run}}
HTTP 200
[Asserts]
jsonpath "$.items[0].like_count" == 2
jsonpath "$.items[0].comment_count" == 0
jsonpath "$.items[0].liked_by_me" == true

GET {{host}}/hashtag-digest
X-Viewer: lk{{run}}_b
[Query]
tags: lk{{run}}
HTTP 200
[Asserts]
jsonpath "$.items[0].posts[0].like_count" == 2
jsonpath "$.items[0].posts[0].liked_by_me" == true

# unlike: 200 with the post; again: still 200
DELETE {{host}}/posts/{{p}}/likes
X-Viewer: lk{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.liked_by_me" == false
jsonpath "$.like_count" == 1

DELETE {{host}}/posts/{{p}}/likes
X-Viewer: lk{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.liked_by_me" == false
jsonpath "$.like_count" == 1

# a viewer is required and must exist
POST {{host}}/posts/{{p}}/likes
HTTP 401

DELETE {{host}}/posts/{{p}}/likes
HTTP 401

POST {{host}}/posts/{{p}}/likes
X-Viewer: nobody_{{run}}
HTTP 401

# unknown, malformed, not visible → 404
POST {{host}}/posts/00000000-0000-0000-0000-000000000000/likes
X-Viewer: lk{{run}}_b
HTTP 404

POST {{host}}/posts/not-an-id/likes
X-Viewer: lk{{run}}_b
HTTP 404

POST {{host}}/posts/{{q}}/likes
X-Viewer: lk{{run}}_out
HTTP 404

DELETE {{host}}/posts/{{q}}/likes
X-Viewer: lk{{run}}_out
HTTP 404

GET {{host}}/posts/{{q}}/likes
X-Viewer: lk{{run}}_out
HTTP 404

# a follower of the private account can like; the counter is the same for everyone who sees the post
POST {{host}}/users/lk{{run}}_pv/followers
X-Viewer: lk{{run}}_fol
HTTP 202

POST {{host}}/users/lk{{run}}_pv/follow-requests/lk{{run}}_fol/approve
X-Viewer: lk{{run}}_pv
HTTP 200

POST {{host}}/posts/{{q}}/likes
X-Viewer: lk{{run}}_fol
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true
jsonpath "$.like_count" == 1

POST {{host}}/posts/{{q}}/likes
X-Viewer: lk{{run}}_pv
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true
jsonpath "$.like_count" == 2

GET {{host}}/posts/{{q}}
X-Viewer: lk{{run}}_pv
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2
jsonpath "$.comment_count" == 0
jsonpath "$.liked_by_me" == true

# a deleted user's like does not count, and counts again after restore
DELETE {{host}}/users/lk{{run}}_c
HTTP 200

GET {{host}}/posts/{{p}}
X-Viewer: lk{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 0

POST {{host}}/users/deleted/{{c_id}}/restore
HTTP 200

GET {{host}}/posts/{{p}}
X-Viewer: lk{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.like_count" == 1
jsonpath "$.comment_count" == 0

# a post of a deleted author cannot be liked
DELETE {{host}}/users/lk{{run}}_a
HTTP 200

POST {{host}}/posts/{{p}}/likes
X-Viewer: lk{{run}}_b
HTTP 404

