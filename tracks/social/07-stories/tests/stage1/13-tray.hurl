# The tray: own entry first, then authors with unseen stories, then the rest; newest first inside each part.

POST {{host}}/users
{ "username": "tr{{run}}_v", "email": "tr{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "tr{{run}}_a", "email": "tr{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "tr{{run}}_b", "email": "tr{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "tr{{run}}_c", "email": "tr{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "tr{{run}}_d", "email": "tr{{run}}_d@example.com", "password": "12345678", "display_name": "D" }
HTTP 201

POST {{host}}/users
{ "username": "tr{{run}}_pv", "email": "tr{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201

PATCH {{host}}/users/tr{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users/tr{{run}}_a/followers
X-Viewer: tr{{run}}_v
HTTP 201

POST {{host}}/users/tr{{run}}_b/followers
X-Viewer: tr{{run}}_v
HTTP 201

POST {{host}}/users/tr{{run}}_c/followers
X-Viewer: tr{{run}}_v
HTTP 201

POST {{host}}/users/tr{{run}}_pv/followers
X-Viewer: tr{{run}}_v
HTTP 202

POST {{host}}/users/tr{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
a1: jsonpath "$.id"

POST {{host}}/users/tr{{run}}_b/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
b1: jsonpath "$.id"

POST {{host}}/users/tr{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
a2: jsonpath "$.id"

POST {{host}}/users/tr{{run}}_d/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
d1: jsonpath "$.id"

POST {{host}}/users/tr{{run}}_pv/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/users/tr{{run}}_c/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
c1: jsonpath "$.id"

POST {{host}}/users/tr{{run}}_v/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
v1: jsonpath "$.id"

# own first; then all unseen, by the latest story: c1, a2, b1. d is not followed, pv only requested
GET {{host}}/stories
X-Viewer: tr{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].author.username" == "tr{{run}}_v"
jsonpath "$.items[1].author.username" == "tr{{run}}_c"
jsonpath "$.items[2].author.username" == "tr{{run}}_a"
jsonpath "$.items[3].author.username" == "tr{{run}}_b"
jsonpath "$.items[0].has_unseen" == false
jsonpath "$.items[1].has_unseen" == true
jsonpath "$.items[2].has_unseen" == true
jsonpath "$.items[3].has_unseen" == true
jsonpath "$.items[2].stories" count == 2
jsonpath "$.items[2].stories[0].id" == "{{a1}}"

# v has seen all of c: c goes to the seen part
POST {{host}}/stories/{{c1}}/views
X-Viewer: tr{{run}}_v
HTTP 204

GET {{host}}/stories
X-Viewer: tr{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].author.username" == "tr{{run}}_v"
jsonpath "$.items[1].author.username" == "tr{{run}}_a"
jsonpath "$.items[2].author.username" == "tr{{run}}_b"
jsonpath "$.items[3].author.username" == "tr{{run}}_c"
jsonpath "$.items[0].has_unseen" == false
jsonpath "$.items[1].has_unseen" == true
jsonpath "$.items[2].has_unseen" == true
jsonpath "$.items[3].has_unseen" == false

# one of a's two: a still has unseen
POST {{host}}/stories/{{a1}}/views
X-Viewer: tr{{run}}_v
HTTP 204

GET {{host}}/stories
X-Viewer: tr{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].author.username" == "tr{{run}}_v"
jsonpath "$.items[1].author.username" == "tr{{run}}_a"
jsonpath "$.items[2].author.username" == "tr{{run}}_b"
jsonpath "$.items[3].author.username" == "tr{{run}}_c"
jsonpath "$.items[0].has_unseen" == false
jsonpath "$.items[1].has_unseen" == true
jsonpath "$.items[2].has_unseen" == true
jsonpath "$.items[3].has_unseen" == false
jsonpath "$.items[1].stories[0].seen" == true

# pv approves v
POST {{host}}/users/tr{{run}}_pv/follow-requests/tr{{run}}_v/approve
X-Viewer: tr{{run}}_pv
HTTP 200

GET {{host}}/stories
X-Viewer: tr{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 5
jsonpath "$.items[0].author.username" == "tr{{run}}_v"
jsonpath "$.items[1].author.username" == "tr{{run}}_pv"
jsonpath "$.items[2].author.username" == "tr{{run}}_a"
jsonpath "$.items[3].author.username" == "tr{{run}}_b"
jsonpath "$.items[4].author.username" == "tr{{run}}_c"
jsonpath "$.items[0].has_unseen" == false
jsonpath "$.items[1].has_unseen" == true
jsonpath "$.items[2].has_unseen" == true
jsonpath "$.items[3].has_unseen" == true
jsonpath "$.items[4].has_unseen" == false

# unfollowing b removes b
DELETE {{host}}/users/tr{{run}}_b/followers/tr{{run}}_v
X-Viewer: tr{{run}}_v
HTTP 204

GET {{host}}/stories
X-Viewer: tr{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].author.username" == "tr{{run}}_v"
jsonpath "$.items[1].author.username" == "tr{{run}}_pv"
jsonpath "$.items[2].author.username" == "tr{{run}}_a"
jsonpath "$.items[3].author.username" == "tr{{run}}_c"
jsonpath "$.items[0].has_unseen" == false
jsonpath "$.items[1].has_unseen" == true
jsonpath "$.items[2].has_unseen" == true
jsonpath "$.items[3].has_unseen" == false

GET {{host}}/stories
HTTP 401

