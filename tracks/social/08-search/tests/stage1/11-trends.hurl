# Trending in the network: the last 24 hours (sliding) vs the 24 hours before. One post of b was published
# 23:59:50 ago: it slides out of the window during this test. Keep this file fast at the start.

POST {{host}}/users
{ "username": "tn{{run}}_v", "email": "tn{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "tn{{run}}_a", "email": "tn{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201
[Captures]
a_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "tn{{run}}_b", "email": "tn{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "tn{{run}}_c", "email": "tn{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "tn{{run}}_d", "email": "tn{{run}}_d@example.com", "password": "12345678", "display_name": "D" }
HTTP 201

POST {{host}}/users/tn{{run}}_b/posts
{ "text": "#tn{{run}}a late", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_23h59m50s}}" }
HTTP 201
[Captures]
b1: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_v/posts
{ "text": "#tn{{run}}a #tn{{run}}b", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
v1: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_a/posts
{ "text": "#tn{{run}}a", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a1: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_a/posts
{ "text": "#tn{{run}}a #tn{{run}}c", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_23h}}" }
HTTP 201
[Captures]
a2: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_a/posts
{ "text": "#tn{{run}}b", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_25h}}" }
HTTP 201
[Captures]
a3: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_a/posts
{ "text": "#tn{{run}}d", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_49h}}" }
HTTP 201
[Captures]
a4: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_b/posts
{ "text": "#tn{{run}}c", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_25h}}" }
HTTP 201
[Captures]
b2: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_c/posts
{ "text": "#tn{{run}}c #tn{{run}}e", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
c1: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_d/posts
{ "text": "#tn{{run}}a #tn{{run}}ax", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
d1: jsonpath "$.id"

POST {{host}}/users/tn{{run}}_a/followers
X-Viewer: tn{{run}}_v
HTTP 201

POST {{host}}/users/tn{{run}}_b/followers
X-Viewer: tn{{run}}_v
HTTP 201

POST {{host}}/users/tn{{run}}_c/followers
X-Viewer: tn{{run}}_v
HTTP 201

# tn{{run}}a: v, a (twice), b → 3 authors, 4 posts. tn{{run}}c: a, c now, b before. tn{{run}}b: v now, a before. tn{{run}}e: c.
# tn{{run}}d is older than 48 h; d is not followed.
GET {{host}}/trends/hashtags
X-Viewer: tn{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].tag" == "tn{{run}}a"
jsonpath "$.items[0].authors" == 3
jsonpath "$.items[0].posts" == 4
jsonpath "$.items[0].previous_authors" == 0
jsonpath "$.items[1].tag" == "tn{{run}}c"
jsonpath "$.items[1].authors" == 2
jsonpath "$.items[1].posts" == 2
jsonpath "$.items[1].previous_authors" == 1
jsonpath "$.items[2].tag" == "tn{{run}}b"
jsonpath "$.items[2].authors" == 1
jsonpath "$.items[2].posts" == 1
jsonpath "$.items[2].previous_authors" == 1
jsonpath "$.items[3].tag" == "tn{{run}}e"
jsonpath "$.items[3].authors" == 1
jsonpath "$.items[3].posts" == 1
jsonpath "$.items[3].previous_authors" == 0

# limit
GET {{host}}/trends/hashtags
X-Viewer: tn{{run}}_v
[Query]
limit: 2
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].tag" == "tn{{run}}a"
jsonpath "$.items[0].authors" == 3
jsonpath "$.items[0].posts" == 4
jsonpath "$.items[0].previous_authors" == 0
jsonpath "$.items[1].tag" == "tn{{run}}c"
jsonpath "$.items[1].authors" == 2
jsonpath "$.items[1].posts" == 2
jsonpath "$.items[1].previous_authors" == 1

# b's post slides into the previous window (at most 15 s): tn{{run}}a has 2 authors now, 1 before
GET {{host}}/trends/hashtags
X-Viewer: tn{{run}}_v
[Options]
retry: 60
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].tag" == "tn{{run}}a"
jsonpath "$.items[0].authors" == 2
jsonpath "$.items[0].posts" == 3
jsonpath "$.items[0].previous_authors" == 1
jsonpath "$.items[1].tag" == "tn{{run}}c"
jsonpath "$.items[1].authors" == 2
jsonpath "$.items[1].posts" == 2
jsonpath "$.items[1].previous_authors" == 1
jsonpath "$.items[2].tag" == "tn{{run}}b"
jsonpath "$.items[2].authors" == 1
jsonpath "$.items[2].posts" == 1
jsonpath "$.items[2].previous_authors" == 1
jsonpath "$.items[3].tag" == "tn{{run}}e"
jsonpath "$.items[3].authors" == 1
jsonpath "$.items[3].posts" == 1
jsonpath "$.items[3].previous_authors" == 0

# c blocks v: c's posts are not v's network any more
PUT {{host}}/users/tn{{run}}_c/blocks/tn{{run}}_v
X-Viewer: tn{{run}}_c
HTTP 204

GET {{host}}/trends/hashtags
X-Viewer: tn{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].tag" == "tn{{run}}a"
jsonpath "$.items[0].authors" == 2
jsonpath "$.items[0].posts" == 3
jsonpath "$.items[0].previous_authors" == 1
jsonpath "$.items[1].tag" == "tn{{run}}b"
jsonpath "$.items[1].authors" == 1
jsonpath "$.items[1].posts" == 1
jsonpath "$.items[1].previous_authors" == 1
jsonpath "$.items[2].tag" == "tn{{run}}c"
jsonpath "$.items[2].authors" == 1
jsonpath "$.items[2].posts" == 1
jsonpath "$.items[2].previous_authors" == 1

# a deleted author does not count
DELETE {{host}}/users/tn{{run}}_a
HTTP 200

GET {{host}}/trends/hashtags
X-Viewer: tn{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].tag" == "tn{{run}}a"
jsonpath "$.items[0].authors" == 1
jsonpath "$.items[0].posts" == 1
jsonpath "$.items[0].previous_authors" == 1
jsonpath "$.items[1].tag" == "tn{{run}}b"
jsonpath "$.items[1].authors" == 1
jsonpath "$.items[1].posts" == 1
jsonpath "$.items[1].previous_authors" == 0

POST {{host}}/users/deleted/{{a_id}}/restore
HTTP 200

# d's own network: only d
GET {{host}}/trends/hashtags
X-Viewer: tn{{run}}_d
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].tag" == "tn{{run}}a"
jsonpath "$.items[0].authors" == 1
jsonpath "$.items[0].posts" == 1
jsonpath "$.items[0].previous_authors" == 0
jsonpath "$.items[1].tag" == "tn{{run}}ax"
jsonpath "$.items[1].authors" == 1
jsonpath "$.items[1].posts" == 1
jsonpath "$.items[1].previous_authors" == 0

GET {{host}}/trends/hashtags
HTTP 401

GET {{host}}/trends/hashtags
X-Viewer: tn{{run}}_v
[Query]
limit: 51
HTTP 422

