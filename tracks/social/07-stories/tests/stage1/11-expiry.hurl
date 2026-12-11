# 24 hours. e1 was published 23:59:50 ago: it expires during this test. Keep this file fast at the start.

POST {{host}}/users
{ "username": "ex{{run}}_a", "email": "ex{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "ex{{run}}_b", "email": "ex{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users/ex{{run}}_a/stories
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "published_at": "{{ago_23h59m50s}}" }
HTTP 201
[Captures]
e1: jsonpath "$.id"

POST {{host}}/users/ex{{run}}_a/stories
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "published_at": "{{ago_23h}}" }
HTTP 201
[Captures]
e2: jsonpath "$.id"

POST {{host}}/users/ex{{run}}_a/stories
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "published_at": "{{ago_25h}}" }
HTTP 201
[Captures]
e3: jsonpath "$.id"

POST {{host}}/users/ex{{run}}_a/stories
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "published_at": "{{ago_49h}}" }
HTTP 201
[Captures]
e4: jsonpath "$.id"

POST {{host}}/users/ex{{run}}_a/stories
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
n1: jsonpath "$.id"

# active: e1 (for a few more seconds), e2, n1; e3 and e4 were accepted but have expired
GET {{host}}/users/ex{{run}}_a/stories
X-Viewer: ex{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{e1}}"
jsonpath "$.items[1].id" == "{{e2}}"
jsonpath "$.items[2].id" == "{{n1}}"

POST {{host}}/stories/{{e1}}/views
X-Viewer: ex{{run}}_b
HTTP 204

GET {{host}}/stories/{{e3}}
X-Viewer: ex{{run}}_a
HTTP 404

# wait until e1 expires (at most 15 s)
GET {{host}}/users/ex{{run}}_a/stories
X-Viewer: ex{{run}}_b
[Options]
retry: 60
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{e2}}"
jsonpath "$.items[1].id" == "{{n1}}"

GET {{host}}/stories/{{e1}}
X-Viewer: ex{{run}}_b
HTTP 404

GET {{host}}/stories/{{e1}}
X-Viewer: ex{{run}}_a
HTTP 404

POST {{host}}/stories/{{e1}}/views
X-Viewer: ex{{run}}_b
HTTP 404

DELETE {{host}}/stories/{{e1}}
X-Viewer: ex{{run}}_a
HTTP 404

# the author still sees who viewed it, for 48 hours after publishing
GET {{host}}/stories/{{e1}}/viewers
X-Viewer: ex{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "ex{{run}}_b"

GET {{host}}/stories/{{e3}}/viewers
X-Viewer: ex{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/stories/{{e4}}/viewers
X-Viewer: ex{{run}}_a
HTTP 404

