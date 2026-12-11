# Views: once per viewer, the author sees who and how many.

POST {{host}}/users
{ "username": "vw{{run}}_a", "email": "vw{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "vw{{run}}_b", "email": "vw{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "vw{{run}}_c", "email": "vw{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "vw{{run}}_d", "email": "vw{{run}}_d@example.com", "password": "12345678", "display_name": "D" }
HTTP 201
[Captures]
d_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "vw{{run}}_x", "email": "vw{{run}}_x@example.com", "password": "12345678", "display_name": "X" }
HTTP 201

POST {{host}}/users
{ "username": "vw{{run}}_y", "email": "vw{{run}}_y@example.com", "password": "12345678", "display_name": "Y" }
HTTP 201

POST {{host}}/users/vw{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
s: jsonpath "$.id"

POST {{host}}/users/vw{{run}}_y/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "audience": "close_friends" }
HTTP 201
[Captures]
ys: jsonpath "$.id"

POST {{host}}/stories/{{s}}/views
X-Viewer: vw{{run}}_b
[Options]
delay: 3
HTTP 204

POST {{host}}/stories/{{s}}/views
X-Viewer: vw{{run}}_c
[Options]
delay: 3
HTTP 204

POST {{host}}/stories/{{s}}/views
X-Viewer: vw{{run}}_d
[Options]
delay: 3
HTTP 204

# again: nothing changes, b stays the oldest view
POST {{host}}/stories/{{s}}/views
X-Viewer: vw{{run}}_b
[Options]
delay: 3
HTTP 204

# the author's own view is not recorded
POST {{host}}/stories/{{s}}/views
X-Viewer: vw{{run}}_a
[Options]
delay: 3
HTTP 204

GET {{host}}/stories/{{s}}/viewers
X-Viewer: vw{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "vw{{run}}_d"
jsonpath "$.items[2].username" == "vw{{run}}_b"
jsonpath "$.items[0].viewed_at" isString
jsonpath "$.next_cursor" == null

GET {{host}}/stories/{{s}}
X-Viewer: vw{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.view_count" == 3
jsonpath "$.seen" == false

GET {{host}}/stories/{{s}}
X-Viewer: vw{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.seen" == true
jsonpath "$.view_count" == null

GET {{host}}/stories/{{s}}
X-Viewer: vw{{run}}_x
HTTP 200
[Asserts]
jsonpath "$.seen" == false

GET {{host}}/stories/{{s}}
HTTP 200
[Asserts]
jsonpath "$.seen" == false

# pages
GET {{host}}/stories/{{s}}/viewers
X-Viewer: vw{{run}}_a
[Query]
limit: 2
HTTP 200
[Captures]
vc: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/stories/{{s}}/viewers
X-Viewer: vw{{run}}_a
[Query]
limit: 2
cursor: {{vc}}
HTTP 200
[Asserts]
jsonpath "$.items[0].username" == "vw{{run}}_b"

# not the author
GET {{host}}/stories/{{s}}/viewers
X-Viewer: vw{{run}}_b
HTTP 403

GET {{host}}/stories/{{s}}/viewers
HTTP 401

# a deleted viewer is not listed or counted
DELETE {{host}}/users/vw{{run}}_d
HTTP 200

GET {{host}}/stories/{{s}}
X-Viewer: vw{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.view_count" == 2

POST {{host}}/users/deleted/{{d_id}}/restore
HTTP 200

GET {{host}}/stories/{{s}}
X-Viewer: vw{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.view_count" == 3

# a story you cannot see cannot be viewed
POST {{host}}/stories/{{ys}}/views
X-Viewer: vw{{run}}_b
HTTP 404

POST {{host}}/stories/{{s}}/views
HTTP 401

