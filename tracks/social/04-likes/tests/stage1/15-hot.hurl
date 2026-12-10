# Hot posts: likes given in a period, over posts visible to the viewer. The period is bounded by the
# created_at of two marker posts, so it is measured on the server's clock.

POST {{host}}/users
{ "username": "ht{{run}}_a", "email": "ht{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "ht{{run}}_pv", "email": "ht{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201

PATCH {{host}}/users/ht{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "ht{{run}}_u1", "email": "ht{{run}}_u1@example.com", "password": "12345678", "display_name": "U1" }
HTTP 201

POST {{host}}/users
{ "username": "ht{{run}}_u2", "email": "ht{{run}}_u2@example.com", "password": "12345678", "display_name": "U2" }
HTTP 201

POST {{host}}/users
{ "username": "ht{{run}}_u3", "email": "ht{{run}}_u3@example.com", "password": "12345678", "display_name": "U3" }
HTTP 201
[Captures]
u3_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "ht{{run}}_u4", "email": "ht{{run}}_u4@example.com", "password": "12345678", "display_name": "U4" }
HTTP 201

POST {{host}}/users/ht{{run}}_a/posts
{ "text": "h1", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
h1: jsonpath "$.id"

POST {{host}}/users/ht{{run}}_a/posts
{ "text": "h2", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
h2: jsonpath "$.id"

POST {{host}}/users/ht{{run}}_a/posts
{ "text": "h3", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
h3: jsonpath "$.id"

POST {{host}}/users/ht{{run}}_pv/posts
{ "text": "hp", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
hp: jsonpath "$.id"

# u1..u4 follow the private account, so they may like its post
POST {{host}}/users/ht{{run}}_pv/followers
X-Viewer: ht{{run}}_u1
HTTP 202

POST {{host}}/users/ht{{run}}_pv/follow-requests/ht{{run}}_u1/approve
X-Viewer: ht{{run}}_pv
HTTP 200

POST {{host}}/users/ht{{run}}_pv/followers
X-Viewer: ht{{run}}_u2
HTTP 202

POST {{host}}/users/ht{{run}}_pv/follow-requests/ht{{run}}_u2/approve
X-Viewer: ht{{run}}_pv
HTTP 200

POST {{host}}/users/ht{{run}}_pv/followers
X-Viewer: ht{{run}}_u3
HTTP 202

POST {{host}}/users/ht{{run}}_pv/follow-requests/ht{{run}}_u3/approve
X-Viewer: ht{{run}}_pv
HTTP 200

POST {{host}}/users/ht{{run}}_pv/followers
X-Viewer: ht{{run}}_u4
HTTP 202

POST {{host}}/users/ht{{run}}_pv/follow-requests/ht{{run}}_u4/approve
X-Viewer: ht{{run}}_pv
HTTP 200

# a like before the period does not count
POST {{host}}/posts/{{h3}}/likes
X-Viewer: ht{{run}}_u1
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/users/ht{{run}}_a/posts
[Options]
delay: 20
{ "text": "marker from", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
t0: jsonpath "$.created_at"

POST {{host}}/posts/{{h1}}/likes
X-Viewer: ht{{run}}_u1
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{h1}}/likes
X-Viewer: ht{{run}}_u2
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{h1}}/likes
X-Viewer: ht{{run}}_u3
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{h2}}/likes
X-Viewer: ht{{run}}_u1
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{h2}}/likes
X-Viewer: ht{{run}}_u2
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{h3}}/likes
X-Viewer: ht{{run}}_u4
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{hp}}/likes
X-Viewer: ht{{run}}_u1
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{hp}}/likes
X-Viewer: ht{{run}}_u2
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{hp}}/likes
X-Viewer: ht{{run}}_u3
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{hp}}/likes
X-Viewer: ht{{run}}_u4
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{hp}}/likes
X-Viewer: ht{{run}}_pv
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/users/ht{{run}}_a/posts
[Options]
delay: 20
{ "text": "marker to", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
t1: jsonpath "$.created_at"

# most likes in the period first; h3 has 2 likes in total, 1 in the period; the private post is not shown
GET {{host}}/posts/hot
[Query]
from: {{t0}}
to: {{t1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].post.id" == "{{h1}}"
jsonpath "$.items[1].post.id" == "{{h2}}"
jsonpath "$.items[2].post.id" == "{{h3}}"
jsonpath "$.items[0].likes" == 3
jsonpath "$.items[1].likes" == 2
jsonpath "$.items[2].likes" == 1

GET {{host}}/posts/hot
[Query]
from: {{t0}}
to: {{t1}}
HTTP 200
[Asserts]
jsonpath "$.items[0].post.like_count" == 3
jsonpath "$.items[2].post.like_count" == 2

# its author sees it
GET {{host}}/posts/hot
X-Viewer: ht{{run}}_pv
[Query]
from: {{t0}}
to: {{t1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].post.id" == "{{hp}}"
jsonpath "$.items[1].post.id" == "{{h1}}"
jsonpath "$.items[2].post.id" == "{{h2}}"
jsonpath "$.items[3].post.id" == "{{h3}}"
jsonpath "$.items[0].likes" == 5
jsonpath "$.items[1].likes" == 3
jsonpath "$.items[2].likes" == 2
jsonpath "$.items[3].likes" == 1

GET {{host}}/posts/hot
[Query]
from: {{t0}}
to: {{t1}}
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].post.id" == "{{h1}}"
jsonpath "$.items[0].likes" == 3

# from is inclusive: from = the time of the last like in the period (pv's own like of hp)
GET {{host}}/posts/{{hp}}/likes
X-Viewer: ht{{run}}_pv
[Query]
limit: 1
HTTP 200
[Captures]
last: jsonpath "$.items[0].liked_at"
[Asserts]
jsonpath "$.items[0].username" == "ht{{run}}_pv"

GET {{host}}/posts/hot
X-Viewer: ht{{run}}_pv
[Query]
from: {{last}}
to: {{t1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].post.id" == "{{hp}}"
jsonpath "$.items[0].likes" == 1

# u3 is deleted: h1 ties with h2 at 2, the newer post first
DELETE {{host}}/users/ht{{run}}_u3
HTTP 200

GET {{host}}/posts/hot
[Query]
from: {{t0}}
to: {{t1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].post.id" == "{{h2}}"
jsonpath "$.items[1].post.id" == "{{h1}}"
jsonpath "$.items[2].post.id" == "{{h3}}"
jsonpath "$.items[0].likes" == 2
jsonpath "$.items[1].likes" == 2
jsonpath "$.items[2].likes" == 1

POST {{host}}/users/deleted/{{u3_id}}/restore
HTTP 200

GET {{host}}/posts/hot
[Query]
from: {{t0}}
to: {{t1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].post.id" == "{{h1}}"
jsonpath "$.items[1].post.id" == "{{h2}}"
jsonpath "$.items[2].post.id" == "{{h3}}"
jsonpath "$.items[0].likes" == 3
jsonpath "$.items[1].likes" == 2
jsonpath "$.items[2].likes" == 1

# validation
GET {{host}}/posts/hot
[Query]
from: {{t1}}
to: {{t0}}
HTTP 422

GET {{host}}/posts/hot
[Query]
from: 2024-01-01T00:00:00Z
to: 2024-02-02T00:00:00Z
HTTP 422

GET {{host}}/posts/hot
[Query]
from: {{t0}}
HTTP 422

GET {{host}}/posts/hot
[Query]
from: {{t0}}
to: {{t1}}
limit: 51
HTTP 422

