# Scheduled stories: published at {{in_10s}} (10 s after this step started). Invisible until then, and the push to
# close friends comes at that moment, not before. Keep this file fast at the start.

POST {{host}}/users
{ "username": "sc{{run}}_a", "email": "sc{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "sc{{run}}_b", "email": "sc{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "sc{{run}}_c", "email": "sc{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201
[Captures]
c_id: jsonpath "$.id"

PUT {{host}}/users/sc{{run}}_a/close-friends/sc{{run}}_b
X-Viewer: sc{{run}}_a
[Options]
delay: 3
HTTP 204

PUT {{host}}/users/sc{{run}}_a/close-friends/sc{{run}}_c
X-Viewer: sc{{run}}_a
[Options]
delay: 3
HTTP 204

POST {{host}}/users/sc{{run}}_a/stories
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "audience": "close_friends", "published_at": "{{in_10s}}" }
HTTP 201
[Captures]
cf: jsonpath "$.id"

POST {{host}}/users/sc{{run}}_a/stories
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "published_at": "{{in_10s}}" }
HTTP 201
[Captures]
ev: jsonpath "$.id"

POST {{host}}/users/sc{{run}}_a/stories
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "audience": "close_friends", "published_at": "{{in_10s}}" }
HTTP 201
[Captures]
gone: jsonpath "$.id"

# cancelled: a deleted scheduled story, and c removed from the list before the moment
DELETE {{host}}/stories/{{gone}}
X-Viewer: sc{{run}}_a
HTTP 204

DELETE {{host}}/users/sc{{run}}_a/close-friends/sc{{run}}_c
X-Viewer: sc{{run}}_a
HTTP 204

GET {{host}}/users/sc{{run}}_a/stories/scheduled
X-Viewer: sc{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[*].id" includes "{{cf}}"

GET {{host}}/users/sc{{run}}_a/stories/scheduled
X-Viewer: sc{{run}}_b
HTTP 403

# not yet: not visible, no push
GET {{host}}/users/sc{{run}}_a/stories
X-Viewer: sc{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/stories/{{cf}}
X-Viewer: sc{{run}}_b
HTTP 404

GET {{host}}/stories/{{cf}}
X-Viewer: sc{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.id" == "{{cf}}"

# 2 s later: still no push for b and c
GET {{push}}/_mock/pushes
[Options]
delay: 2000
[Query]
user_id: {{b_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

GET {{push}}/_mock/pushes
[Query]
user_id: {{c_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

# the moment comes (at most 15 s): both are visible to b, and b gets one push
GET {{host}}/users/sc{{run}}_a/stories
X-Viewer: sc{{run}}_b
[Options]
retry: 60
retry-interval: 250
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[*].id" includes "{{cf}}"
jsonpath "$.items[*].id" includes "{{ev}}"

GET {{push}}/_mock/pushes
[Options]
retry: 25
retry-interval: 200
[Query]
user_id: {{b_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[*].text" includes "sc{{run}}_a shared a story with close friends"
jsonpath "$.delivered[*].type" not includes "like"

GET {{push}}/_mock/pushes
[Options]
delay: 2000
[Query]
user_id: {{c_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

GET {{host}}/users/sc{{run}}_a/stories/scheduled
X-Viewer: sc{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

