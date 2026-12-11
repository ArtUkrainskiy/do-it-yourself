# The cluster fails: errors, an outage, a slow cluster. The API does not wait; the documents end up right.

PUT {{search}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "if{{run}}_a", "email": "if{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "if{{run}}_b", "email": "if{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "if{{run}}_c", "email": "if{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

# the first 2 attempts of every write fail — after the write was applied
PUT {{search}}/_mock/mode
{"fail_first": 2, "fail": "after"}
HTTP 200

POST {{host}}/users/if{{run}}_a/posts
[Options]
delay: 3
{ "text": "first", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p1: jsonpath "$.id"

PATCH {{host}}/posts/{{p1}}
{ "text": "second" }
HTTP 200

POST {{host}}/posts/{{p1}}/likes
X-Viewer: if{{run}}_b
HTTP 201

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 60
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.doc.text" == "second"
jsonpath "$.doc.like_count" == 1

# ... and before it was applied; several changes in a row
PUT {{search}}/_mock/mode
{"fail_first": 1, "fail": "before"}
HTTP 200

PATCH {{host}}/posts/{{p1}}
{ "text": "edit 1" }
HTTP 200

PATCH {{host}}/posts/{{p1}}
{ "text": "edit 2" }
HTTP 200

PATCH {{host}}/posts/{{p1}}
{ "text": "edit 3" }
HTTP 200

PATCH {{host}}/posts/{{p1}}
{ "text": "edit 4" }
HTTP 200

PATCH {{host}}/posts/{{p1}}
{ "text": "edit 5" }
HTTP 200

POST {{host}}/posts/{{p1}}/likes
X-Viewer: if{{run}}_c
HTTP 201

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 60
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.doc.text" == "edit 5"
jsonpath "$.doc.like_count" == 2

# the cluster is down: the API works and is fast
PUT {{search}}/_mock/mode
{"down": true}
HTTP 200

POST {{host}}/users/if{{run}}_a/posts
[Options]
delay: 3
{ "text": "while down", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"
[Asserts]
duration < 1000

PATCH {{host}}/posts/{{p1}}
{ "text": "while down" }
HTTP 200
[Asserts]
duration < 1000

POST {{host}}/posts/{{p2}}/likes
X-Viewer: if{{run}}_b
HTTP 201
[Asserts]
duration < 1000

DELETE {{host}}/posts/{{p1}}/likes
X-Viewer: if{{run}}_c
HTTP 200
[Asserts]
duration < 1000

GET {{search}}/_mock/docs/{{p2}}
[Options]
delay: 1000
HTTP 404

# it is back: everything arrives
PUT {{search}}/_mock/mode
{}
HTTP 200

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 60
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.doc.text" == "while down"
jsonpath "$.doc.like_count" == 1

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.text" == "while down"
jsonpath "$.doc.like_count" == 1

# a slow cluster (3 s per write): the API does not wait
PUT {{search}}/_mock/mode
{"delay_ms": 3000}
HTTP 200

PATCH {{host}}/posts/{{p2}}
{ "text": "slow" }
HTTP 200
[Asserts]
duration < 1000

POST {{host}}/posts/{{p2}}/likes
X-Viewer: if{{run}}_c
HTTP 201
[Asserts]
duration < 1000

DELETE {{host}}/posts/{{p1}}
HTTP 204
[Asserts]
duration < 1000

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 60
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.doc.text" == "slow"
jsonpath "$.doc.like_count" == 2

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 60
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.deleted" == true

PUT {{search}}/_mock/mode
{}
HTTP 200

