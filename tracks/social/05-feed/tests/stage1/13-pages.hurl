# A cursor is a position, not an offset: new posts on top and deletes do not shift the next page.

POST {{host}}/users
{ "username": "pg{{run}}_v", "email": "pg{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "pg{{run}}_a", "email": "pg{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "pg{{run}}_b", "email": "pg{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users/pg{{run}}_a/followers
X-Viewer: pg{{run}}_v
HTTP 201

POST {{host}}/users/pg{{run}}_b/followers
X-Viewer: pg{{run}}_v
HTTP 201

POST {{host}}/users/pg{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/users/pg{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/users/pg{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p3: jsonpath "$.id"

POST {{host}}/users/pg{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p4: jsonpath "$.id"

POST {{host}}/users/pg{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p5: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 5
jsonpath "$.items[0].id" == "{{p5}}"
jsonpath "$.items[1].id" == "{{p4}}"
jsonpath "$.items[2].id" == "{{p3}}"
jsonpath "$.items[3].id" == "{{p2}}"
jsonpath "$.items[4].id" == "{{p1}}"

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Query]
limit: 2
HTTP 200
[Captures]
c1: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items[1].id" == "{{p4}}"

# two new posts on top while v reads page 1
POST {{host}}/users/pg{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p6: jsonpath "$.id"

POST {{host}}/users/pg{{run}}_b/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
q1: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 7
jsonpath "$.items[0].id" == "{{q1}}"
jsonpath "$.items[1].id" == "{{p6}}"
jsonpath "$.items[2].id" == "{{p5}}"
jsonpath "$.items[3].id" == "{{p4}}"
jsonpath "$.items[4].id" == "{{p3}}"
jsonpath "$.items[5].id" == "{{p2}}"
jsonpath "$.items[6].id" == "{{p1}}"

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Query]
limit: 2
cursor: {{c1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{p3}}"
jsonpath "$.items[1].id" == "{{p2}}"

# the post right after the cursor is deleted
DELETE {{host}}/posts/{{p3}}
HTTP 204

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 2
cursor: {{c1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{p2}}"
jsonpath "$.items[1].id" == "{{p1}}"

# three posts with the same created_at: one per page, each once
POST {{host}}/users/pg{{run}}_b/posts
[Options]
delay: 3
{ "text": "tie 1", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_1d}}" }
HTTP 201
[Captures]
t1: jsonpath "$.id"

POST {{host}}/users/pg{{run}}_b/posts
[Options]
delay: 3
{ "text": "tie 2", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_1d}}" }
HTTP 201
[Captures]
t2: jsonpath "$.id"

POST {{host}}/users/pg{{run}}_b/posts
[Options]
delay: 3
{ "text": "tie 3", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_1d}}" }
HTTP 201
[Captures]
t3: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 9

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Query]
limit: 2
cursor: {{c1}}
HTTP 200
[Captures]
tc0: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items[1].id" == "{{p1}}"

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Query]
limit: 1
cursor: {{tc0}}
HTTP 200
[Captures]
k1: jsonpath "$.items[0].id"
tc1: jsonpath "$.next_cursor"

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Query]
limit: 1
cursor: {{tc1}}
HTTP 200
[Captures]
k2: jsonpath "$.items[0].id"
tc2: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items[0].id" != "{{k1}}"

GET {{host}}/feed
X-Viewer: pg{{run}}_v
[Query]
limit: 1
cursor: {{tc2}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" != "{{k1}}"
jsonpath "$.items[0].id" != "{{k2}}"
jsonpath "$.items[0].text" startsWith "tie"
jsonpath "$.next_cursor" == null

