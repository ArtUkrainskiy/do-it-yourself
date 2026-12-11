# Engagement: percentiles of likes and comments over the author's posts in a period (nearest rank).

POST {{host}}/users
{ "username": "en{{run}}_a", "email": "en{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "en{{run}}_o", "email": "en{{run}}_o@example.com", "password": "12345678", "display_name": "O" }
HTTP 201

POST {{host}}/users
{ "username": "en{{run}}_l0", "email": "en{{run}}_l0@example.com", "password": "12345678", "display_name": "L0" }
HTTP 201
[Captures]
l0_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "en{{run}}_l1", "email": "en{{run}}_l1@example.com", "password": "12345678", "display_name": "L1" }
HTTP 201
[Captures]
l1_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "en{{run}}_l2", "email": "en{{run}}_l2@example.com", "password": "12345678", "display_name": "L2" }
HTTP 201
[Captures]
l2_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "en{{run}}_l3", "email": "en{{run}}_l3@example.com", "password": "12345678", "display_name": "L3" }
HTTP 201
[Captures]
l3_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "en{{run}}_l4", "email": "en{{run}}_l4@example.com", "password": "12345678", "display_name": "L4" }
HTTP 201
[Captures]
l4_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "en{{run}}_l5", "email": "en{{run}}_l5@example.com", "password": "12345678", "display_name": "L5" }
HTTP 201
[Captures]
l5_id: jsonpath "$.id"

POST {{host}}/users/en{{run}}_a/posts
[Options]
delay: 3
{ "text": "one", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2025-03-01T00:00:00Z" }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/users/en{{run}}_a/posts
[Options]
delay: 3
{ "text": "two", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2025-03-10T12:00:00Z" }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/users/en{{run}}_a/posts
[Options]
delay: 3
{ "text": "three", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2025-03-20T12:00:00Z" }
HTTP 201
[Captures]
p3: jsonpath "$.id"

POST {{host}}/users/en{{run}}_a/posts
[Options]
delay: 3
{ "text": "four", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2025-03-31T23:59:59Z" }
HTTP 201
[Captures]
p4: jsonpath "$.id"

POST {{host}}/users/en{{run}}_a/posts
[Options]
delay: 3
{ "text": "before", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2025-02-28T23:59:59Z" }
HTTP 201
[Captures]
out1: jsonpath "$.id"

POST {{host}}/users/en{{run}}_a/posts
[Options]
delay: 3
{ "text": "after", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2025-04-01T00:00:00Z" }
HTTP 201
[Captures]
out2: jsonpath "$.id"

# likes: p1 0, p2 1, p3 3, p4 6; the posts outside the period get likes too
POST {{host}}/posts/{{p2}}/likes
X-Viewer: en{{run}}_l0
HTTP 201

POST {{host}}/posts/{{p3}}/likes
X-Viewer: en{{run}}_l0
HTTP 201

POST {{host}}/posts/{{p3}}/likes
X-Viewer: en{{run}}_l1
HTTP 201

POST {{host}}/posts/{{p3}}/likes
X-Viewer: en{{run}}_l2
HTTP 201

POST {{host}}/posts/{{p4}}/likes
X-Viewer: en{{run}}_l0
HTTP 201

POST {{host}}/posts/{{p4}}/likes
X-Viewer: en{{run}}_l1
HTTP 201

POST {{host}}/posts/{{p4}}/likes
X-Viewer: en{{run}}_l2
HTTP 201

POST {{host}}/posts/{{p4}}/likes
X-Viewer: en{{run}}_l3
HTTP 201

POST {{host}}/posts/{{p4}}/likes
X-Viewer: en{{run}}_l4
HTTP 201

POST {{host}}/posts/{{p4}}/likes
X-Viewer: en{{run}}_l5
HTTP 201

POST {{host}}/posts/{{out1}}/likes
X-Viewer: en{{run}}_l0
HTTP 201

POST {{host}}/posts/{{out1}}/likes
X-Viewer: en{{run}}_l1
HTTP 201

POST {{host}}/posts/{{out1}}/likes
X-Viewer: en{{run}}_l2
HTTP 201

POST {{host}}/posts/{{out1}}/likes
X-Viewer: en{{run}}_l3
HTTP 201

POST {{host}}/posts/{{out1}}/likes
X-Viewer: en{{run}}_l4
HTTP 201

POST {{host}}/posts/{{out1}}/likes
X-Viewer: en{{run}}_l5
HTTP 201

POST {{host}}/posts/{{out2}}/likes
X-Viewer: en{{run}}_l0
HTTP 201

POST {{host}}/posts/{{out2}}/likes
X-Viewer: en{{run}}_l1
HTTP 201

POST {{host}}/posts/{{out2}}/likes
X-Viewer: en{{run}}_l2
HTTP 201

POST {{host}}/posts/{{out2}}/likes
X-Viewer: en{{run}}_l3
HTTP 201

POST {{host}}/posts/{{out2}}/likes
X-Viewer: en{{run}}_l4
HTTP 201

POST {{host}}/posts/{{out2}}/likes
X-Viewer: en{{run}}_l5
HTTP 201

# comments: p1 2, p2 0, p3 0, p4 1
POST {{host}}/posts/{{p1}}/comments
X-Viewer: en{{run}}_l0
{ "text": "nice" }
HTTP 201

POST {{host}}/posts/{{p1}}/comments
X-Viewer: en{{run}}_l1
{ "text": "nice" }
HTTP 201

POST {{host}}/posts/{{p4}}/comments
X-Viewer: en{{run}}_l2
{ "text": "nice" }
HTTP 201

POST {{host}}/posts/{{out1}}/comments
X-Viewer: en{{run}}_l0
{ "text": "nice" }
HTTP 201

# likes [0, 1, 3, 6]: p50 is the 2nd value (1, not 2), p90 and p99 the 4th (6). Comments [0, 0, 1, 2]
GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2025-03-01
to: 2025-03-31
HTTP 200
[Asserts]
jsonpath "$.posts" == 4
jsonpath "$.likes.p50" == 1
jsonpath "$.likes.p90" == 6
jsonpath "$.likes.p99" == 6
jsonpath "$.likes.max" == 6
jsonpath "$.likes.total" == 10
jsonpath "$.comments.p50" == 0
jsonpath "$.comments.p90" == 2
jsonpath "$.comments.p99" == 2
jsonpath "$.comments.max" == 2
jsonpath "$.comments.total" == 3

# one day: only p4
GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2025-03-31
to: 2025-03-31
HTTP 200
[Asserts]
jsonpath "$.posts" == 1
jsonpath "$.likes.p50" == 6
jsonpath "$.likes.p90" == 6
jsonpath "$.likes.p99" == 6
jsonpath "$.likes.max" == 6
jsonpath "$.likes.total" == 6
jsonpath "$.comments.p50" == 1
jsonpath "$.comments.p90" == 1
jsonpath "$.comments.p99" == 1
jsonpath "$.comments.max" == 1
jsonpath "$.comments.total" == 1

# a deleted liker (and commenter) does not count: likes [0, 0, 2, 5], comments [0, 0, 1, 1]
DELETE {{host}}/users/en{{run}}_l0
HTTP 200

GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2025-03-01
to: 2025-03-31
HTTP 200
[Asserts]
jsonpath "$.posts" == 4
jsonpath "$.likes.p50" == 0
jsonpath "$.likes.p90" == 5
jsonpath "$.likes.p99" == 5
jsonpath "$.likes.max" == 5
jsonpath "$.likes.total" == 7
jsonpath "$.comments.p50" == 0
jsonpath "$.comments.p90" == 1
jsonpath "$.comments.p99" == 1
jsonpath "$.comments.max" == 1
jsonpath "$.comments.total" == 2

POST {{host}}/users/deleted/{{l0_id}}/restore
HTTP 200

GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2025-03-01
to: 2025-03-31
HTTP 200
[Asserts]
jsonpath "$.posts" == 4
jsonpath "$.likes.p50" == 1
jsonpath "$.likes.p90" == 6
jsonpath "$.likes.p99" == 6
jsonpath "$.likes.max" == 6
jsonpath "$.likes.total" == 10
jsonpath "$.comments.p50" == 0
jsonpath "$.comments.p90" == 2
jsonpath "$.comments.p99" == 2
jsonpath "$.comments.max" == 2
jsonpath "$.comments.total" == 3

# a deleted post does not count
DELETE {{host}}/posts/{{p1}}
HTTP 204

GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2025-03-01
to: 2025-03-31
HTTP 200
[Asserts]
jsonpath "$.posts" == 3
jsonpath "$.likes.p50" == 3
jsonpath "$.likes.p90" == 6
jsonpath "$.likes.p99" == 6
jsonpath "$.likes.max" == 6
jsonpath "$.likes.total" == 10
jsonpath "$.comments.p50" == 0
jsonpath "$.comments.p90" == 1
jsonpath "$.comments.p99" == 1
jsonpath "$.comments.max" == 1
jsonpath "$.comments.total" == 1

# no posts
GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2024-01-01
to: 2024-12-31
HTTP 200
[Asserts]
jsonpath "$.posts" == 0
jsonpath "$.likes.p50" == null
jsonpath "$.likes.p90" == null
jsonpath "$.likes.p99" == null
jsonpath "$.likes.max" == null
jsonpath "$.likes.total" == 0
jsonpath "$.comments.p50" == null
jsonpath "$.comments.p90" == null
jsonpath "$.comments.p99" == null
jsonpath "$.comments.max" == null
jsonpath "$.comments.total" == 0

# the author only
GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_o
[Query]
from: 2025-03-01
to: 2025-03-31
HTTP 403

GET {{host}}/users/en{{run}}_a/engagement
[Query]
from: 2025-03-01
to: 2025-03-31
HTTP 401

GET {{host}}/users/nobody_{{run}}/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2025-03-01
to: 2025-03-31
HTTP 404

GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2025-03-31
to: 2025-03-01
HTTP 422

GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: 2024-01-01
to: 2025-01-01
HTTP 422

GET {{host}}/users/en{{run}}_a/engagement
X-Viewer: en{{run}}_a
[Query]
from: march
to: 2025-03-31
HTTP 422

