# Hashtag digest: the latest N posts for each of several tags (top-N per group),
# request order, empty tags, ties on created_at, hidden authors.

POST {{host}}/users
{ "username": "d{{run}}_a", "email": "d1_{{run}}@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "d{{run}}_b", "email": "d2_{{run}}@example.com", "password": "12345678", "display_name": "B" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

POST {{host}}/users/d{{run}}_a/posts
{ "text": "#x{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-05-01T10:00:00.000Z" }
HTTP 201
[Captures]
x1: jsonpath "$.id"

POST {{host}}/users/d{{run}}_a/posts
{ "text": "#x{{run}} #y{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-05-02T10:00:00.000Z" }
HTTP 201
[Captures]
x2: jsonpath "$.id"

POST {{host}}/users/d{{run}}_b/posts
{ "text": "#x{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-05-03T10:00:00.000Z" }
HTTP 201
[Captures]
x3: jsonpath "$.id"

POST {{host}}/users/d{{run}}_a/posts
{ "text": "#x{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-05-04T10:00:00.000Z" }
HTTP 201
[Captures]
x4: jsonpath "$.id"

POST {{host}}/users/d{{run}}_a/posts
{ "text": "#x{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-05-04T10:00:00.000Z" }
HTTP 201
[Captures]
x5: jsonpath "$.id"

# order of the request, duplicates dropped (X… = x…), a tag without posts is included
GET {{host}}/hashtag-digest
[Query]
tags: z{{run}},X{{run}},y{{run}},x{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].tag" == "z{{run}}"
jsonpath "$.items[0].post_count" == 0
jsonpath "$.items[0].posts" count == 0
jsonpath "$.items[1].tag" == "x{{run}}"
jsonpath "$.items[1].post_count" == 5
jsonpath "$.items[1].posts" count == 3
jsonpath "$.items[1].posts[0].created_at" == "2024-05-04T10:00:00.000Z"
jsonpath "$.items[1].posts[1].created_at" == "2024-05-04T10:00:00.000Z"
jsonpath "$.items[1].posts[2].id" == "{{x3}}"
jsonpath "$.items[1].posts[2].author.username" == "d{{run}}_b"
jsonpath "$.items[1].posts[2].hashtags[0]" == "x{{run}}"
jsonpath "$.items[2].tag" == "y{{run}}"
jsonpath "$.items[2].post_count" == 1
jsonpath "$.items[2].posts[0].id" == "{{x2}}"

GET {{host}}/hashtag-digest
[Query]
tags: x{{run}}
per_tag: 10
HTTP 200
[Asserts]
jsonpath "$.items[0].posts" count == 5
jsonpath "$.items[0].posts[4].id" == "{{x1}}"

GET {{host}}/hashtag-digest
[Query]
tags: x{{run}}
per_tag: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].post_count" == 5
jsonpath "$.items[0].posts" count == 1
jsonpath "$.items[0].posts[0].created_at" == "2024-05-04T10:00:00.000Z"

# a hidden author's posts are not counted and not shown
DELETE {{host}}/users/d{{run}}_b
HTTP 200

GET {{host}}/hashtag-digest
[Query]
tags: x{{run}}
HTTP 200
[Asserts]
jsonpath "$.items[0].post_count" == 4
jsonpath "$.items[0].posts" count == 3
jsonpath "$.items[0].posts[2].id" == "{{x2}}"

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

# ── validation ──
GET {{host}}/hashtag-digest
HTTP 422

GET {{host}}/hashtag-digest
[Query]
tags: a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s,t,u
HTTP 422
[Asserts]
jsonpath "$.error.fields.tags" exists

GET {{host}}/hashtag-digest
[Query]
tags: x{{run}}
per_tag: 0
HTTP 422

GET {{host}}/hashtag-digest
[Query]
tags: x{{run}}
per_tag: 11
HTTP 422
