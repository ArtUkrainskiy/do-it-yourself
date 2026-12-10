# Feeds: the author's feed and the hashtag feed. Cursor pagination with equal created_at,
# a new post during paging, hidden authors, a failed request leaves no trace.

POST {{host}}/users
{ "username": "f{{run}}_a", "email": "f1_{{run}}@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "f{{run}}_b", "email": "f2_{{run}}@example.com", "password": "12345678", "display_name": "B" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

POST {{host}}/users/f{{run}}_a/posts
{ "text": "one #feed{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2022-01-01T10:00:00.000Z" }
HTTP 201
[Captures]
a1: jsonpath "$.id"

POST {{host}}/users/f{{run}}_a/posts
{ "text": "two", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2022-01-02T10:00:00.000Z" }
HTTP 201
[Captures]
a2: jsonpath "$.id"

# three posts with exactly the same created_at
POST {{host}}/users/f{{run}}_a/posts
{ "text": "tie #feed{{run}} #tie{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2022-01-03T10:00:00.000Z" }
HTTP 201
[Captures]
a3: jsonpath "$.id"

POST {{host}}/users/f{{run}}_a/posts
{ "text": "tie #tie{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2022-01-03T10:00:00.000Z" }
HTTP 201
[Captures]
a4: jsonpath "$.id"

POST {{host}}/users/f{{run}}_a/posts
{ "text": "tie #tie{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2022-01-03T10:00:00.000Z" }
HTTP 201
[Captures]
a5: jsonpath "$.id"

POST {{host}}/users/f{{run}}_a/posts
{ "text": "now #feed{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a6: jsonpath "$.id"

# a failed post must leave no trace in the feed
POST {{host}}/users/f{{run}}_a/posts
{ "text": "broken #feed{{run}}", "media": [] }
HTTP 422

# ── the author's feed: newest first, pages of 2 ──
GET {{host}}/users/F{{run}}_A/posts
[Query]
limit: 2
HTTP 200
[Captures]
c1: jsonpath "$.next_cursor"
t1: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{a6}}"
jsonpath "$.items[0].author.username" == "f{{run}}_a"
jsonpath "$.items[0].media" count == 1
jsonpath "$.items[1].created_at" == "2022-01-03T10:00:00.000Z"
jsonpath "$.next_cursor" isString

# a new post appears while the client is paging — the next page must not shift
POST {{host}}/users/f{{run}}_a/posts
{ "text": "posted while paging", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a7: jsonpath "$.id"

GET {{host}}/users/f{{run}}_a/posts
[Query]
limit: 2
cursor: {{c1}}
HTTP 200
[Captures]
c2: jsonpath "$.next_cursor"
t2: jsonpath "$.items[0].id"
t3: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].created_at" == "2022-01-03T10:00:00.000Z"
jsonpath "$.items[1].created_at" == "2022-01-03T10:00:00.000Z"
jsonpath "$.items[0].id" != "{{t1}}"
jsonpath "$.items[1].id" != "{{t1}}"
jsonpath "$.items[0].id" != "{{t3}}"

GET {{host}}/users/f{{run}}_a/posts
[Query]
limit: 2
cursor: {{c2}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{a2}}"
jsonpath "$.items[1].id" == "{{a1}}"
jsonpath "$.next_cursor" == null

# the whole feed at once: 7 posts, the failed one is not there
GET {{host}}/users/f{{run}}_a/posts
HTTP 200
[Asserts]
jsonpath "$.items" count == 7
jsonpath "$.items[0].id" == "{{a7}}"
jsonpath "$.items[*].text" not contains "broken #feed{{run}}"
jsonpath "$.next_cursor" == null

# ── the hashtag feed ──
POST {{host}}/users/f{{run}}_b/posts
{ "text": "from b #FEED{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2022-01-02T12:00:00.000Z" }
HTTP 201
[Captures]
b1: jsonpath "$.id"

GET {{host}}/hashtags/Feed{{run}}/posts
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].id" == "{{a6}}"
jsonpath "$.items[1].id" == "{{a3}}"
jsonpath "$.items[2].id" == "{{b1}}"
jsonpath "$.items[2].author.username" == "f{{run}}_b"
jsonpath "$.items[3].id" == "{{a1}}"

GET {{host}}/hashtags/feed{{run}}/posts
[Query]
limit: 3
HTTP 200
[Captures]
hc: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/hashtags/feed{{run}}/posts
[Query]
limit: 3
cursor: {{hc}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{a1}}"
jsonpath "$.next_cursor" == null

# the hashtag feed over three equal created_at: pages of 2, nobody lost or repeated
GET {{host}}/hashtags/tie{{run}}/posts
[Query]
limit: 2
HTTP 200
[Captures]
t1: jsonpath "$.items[0].id"
t2: jsonpath "$.items[1].id"
tc: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/hashtags/tie{{run}}/posts
[Query]
limit: 2
cursor: {{tc}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" != "{{t1}}"
jsonpath "$.items[0].id" != "{{t2}}"
jsonpath "$.next_cursor" == null

# an unknown tag is an empty page, not a 404
GET {{host}}/hashtags/nothing{{run}}/posts
HTTP 200
[Asserts]
jsonpath "$.items" count == 0
jsonpath "$.next_cursor" == null

# ── hidden authors ──
DELETE {{host}}/users/f{{run}}_b
HTTP 200

GET {{host}}/hashtags/feed{{run}}/posts
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[*].id" not contains "{{b1}}"

GET {{host}}/users/f{{run}}_b/posts
HTTP 404

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

GET {{host}}/users/f{{run}}_b/posts
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/users/nobody_{{run}}/posts
HTTP 404

# ── validation ──
GET {{host}}/users/f{{run}}_a/posts
[Query]
limit: 0
HTTP 422

GET {{host}}/users/f{{run}}_a/posts
[Query]
limit: 101
HTTP 422

GET {{host}}/users/f{{run}}_a/posts
[Query]
cursor: not-a-cursor
HTTP 422
[Asserts]
jsonpath "$.error.fields.cursor" exists

GET {{host}}/hashtags/feed{{run}}/posts
[Query]
cursor: not-a-cursor
HTTP 422
