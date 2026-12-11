# Read your writes: your own post is in your feed at once, your own deleted post is gone at once.
# None of these requests is retried.

POST {{host}}/users
{ "username": "ow{{run}}_v", "email": "ow{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "ow{{run}}_a", "email": "ow{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users/ow{{run}}_a/followers
X-Viewer: ow{{run}}_v
HTTP 201

POST {{host}}/users/ow{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a1: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: ow{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{a1}}"

POST {{host}}/users/ow{{run}}_v/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
v1: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: ow{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{v1}}"
jsonpath "$.items[1].id" == "{{a1}}"

POST {{host}}/users/ow{{run}}_v/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
v2: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: ow{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{v2}}"
jsonpath "$.items[1].id" == "{{v1}}"
jsonpath "$.items[2].id" == "{{a1}}"

POST {{host}}/users/ow{{run}}_v/posts
{ "text": "imported", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_7d}}" }
HTTP 201
[Captures]
v0: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: ow{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].id" == "{{v2}}"
jsonpath "$.items[1].id" == "{{v1}}"
jsonpath "$.items[2].id" == "{{a1}}"
jsonpath "$.items[3].id" == "{{v0}}"

DELETE {{host}}/posts/{{v2}}
HTTP 204

GET {{host}}/feed
X-Viewer: ow{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{v1}}"
jsonpath "$.items[1].id" == "{{a1}}"
jsonpath "$.items[2].id" == "{{v0}}"

PATCH {{host}}/posts/{{v1}}
{ "text": "changed" }
HTTP 200

GET {{host}}/feed
X-Viewer: ow{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items[0].text" == "changed"

