# The close friends list, and a push to each close friend when a close-friends story is published.

POST {{host}}/users
{ "username": "cf{{run}}_a", "email": "cf{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "cf{{run}}_b", "email": "cf{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "cf{{run}}_c", "email": "cf{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201
[Captures]
c_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "cf{{run}}_d", "email": "cf{{run}}_d@example.com", "password": "12345678", "display_name": "D" }
HTTP 201
[Captures]
d_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "cf{{run}}_pv", "email": "cf{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201

POST {{host}}/users
{ "username": "cf{{run}}_g", "email": "cf{{run}}_g@example.com", "password": "12345678", "display_name": "G" }
HTTP 201
[Captures]
g_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "cf{{run}}_h", "email": "cf{{run}}_h@example.com", "password": "12345678", "display_name": "H" }
HTTP 201
[Captures]
h_id: jsonpath "$.id"

PUT {{host}}/users/cf{{run}}_a/close-friends/cf{{run}}_b
X-Viewer: cf{{run}}_a
[Options]
delay: 3
HTTP 204

PUT {{host}}/users/cf{{run}}_a/close-friends/cf{{run}}_c
X-Viewer: cf{{run}}_a
[Options]
delay: 3
HTTP 204

PUT {{host}}/users/cf{{run}}_a/close-friends/cf{{run}}_b
X-Viewer: cf{{run}}_a
[Options]
delay: 3
HTTP 204

GET {{host}}/users/cf{{run}}_a/close-friends
X-Viewer: cf{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "cf{{run}}_c"
jsonpath "$.items[1].username" == "cf{{run}}_b"
jsonpath "$.items[0].added_at" isString

DELETE {{host}}/users/cf{{run}}_a/close-friends/cf{{run}}_c
X-Viewer: cf{{run}}_a
HTTP 204

DELETE {{host}}/users/cf{{run}}_a/close-friends/cf{{run}}_c
X-Viewer: cf{{run}}_a
HTTP 204

PUT {{host}}/users/cf{{run}}_a/close-friends/cf{{run}}_a
X-Viewer: cf{{run}}_a
[Options]
delay: 3
HTTP 422

PUT {{host}}/users/cf{{run}}_a/close-friends/nobody_{{run}}
X-Viewer: cf{{run}}_a
[Options]
delay: 3
HTTP 404

GET {{host}}/users/cf{{run}}_a/close-friends
X-Viewer: cf{{run}}_b
HTTP 403

GET {{host}}/users/cf{{run}}_a/close-friends
HTTP 401

PUT {{host}}/users/cf{{run}}_a/close-friends/cf{{run}}_d
X-Viewer: cf{{run}}_b
HTTP 403

# a close-friends story now: a push to b (the only friend); an everyone story and an imported one push nothing
POST {{host}}/users/cf{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "audience": "close_friends" }
HTTP 201
[Captures]
s: jsonpath "$.id"

POST {{host}}/users/cf{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
e: jsonpath "$.id"

POST {{host}}/users/cf{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "audience": "close_friends", "published_at": "{{ago_1d}}" }
HTTP 201
[Captures]
old: jsonpath "$.id"

GET {{push}}/_mock/pushes
[Options]
retry: 25
retry-interval: 200
[Query]
user_id: {{b_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[*].text" includes "cf{{run}}_a shared a story with close friends"
jsonpath "$.delivered[*].type" not includes "like"

GET {{push}}/_mock/pushes
[Query]
user_id: {{c_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

# a private account: a push only to the friend who can see the story (h follows, g does not)
PATCH {{host}}/users/cf{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users/cf{{run}}_pv/followers
X-Viewer: cf{{run}}_h
HTTP 202

POST {{host}}/users/cf{{run}}_pv/follow-requests/cf{{run}}_h/approve
X-Viewer: cf{{run}}_pv
HTTP 200

PUT {{host}}/users/cf{{run}}_pv/close-friends/cf{{run}}_g
X-Viewer: cf{{run}}_pv
[Options]
delay: 3
HTTP 204

PUT {{host}}/users/cf{{run}}_pv/close-friends/cf{{run}}_h
X-Viewer: cf{{run}}_pv
[Options]
delay: 3
HTTP 204

POST {{host}}/users/cf{{run}}_pv/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "audience": "close_friends" }
HTTP 201
[Captures]
ps: jsonpath "$.id"

GET {{push}}/_mock/pushes
[Options]
retry: 25
retry-interval: 200
[Query]
user_id: {{h_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[*].text" includes "cf{{run}}_pv shared a story with close friends"
jsonpath "$.delivered[*].type" not includes "like"

GET {{push}}/_mock/pushes
[Query]
user_id: {{g_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

# after the push arrived, nothing more comes
GET {{push}}/_mock/pushes
[Options]
delay: 1000
[Query]
user_id: {{b_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[*].text" includes "cf{{run}}_a shared a story with close friends"
jsonpath "$.delivered[*].type" not includes "like"

