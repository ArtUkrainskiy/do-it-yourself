# @scheduled checks the retry timestamps and the actual delivery time against the same published_at.
GET {{host}}/users/sc{{run}}_b
HTTP 200
[Captures]
b_id: jsonpath "$.id"

GET {{host}}/users/sc{{run}}_c
HTTP 200
[Captures]
c_id: jsonpath "$.id"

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
jsonpath "$.items[*].id" contains "{{cf}}"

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

# The runner checks each attempt, including an early appearance of just one story.
GET {{host}}/users/sc{{run}}_a/stories
X-Viewer: sc{{run}}_b
[Options]
retry: 125
retry-interval: 100
HTTP 200
[Captures]
scheduled_at: variable "in_10s"
visible_stories: jsonpath "$.items" count
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[*].id" contains "{{cf}}"
jsonpath "$.items[*].id" contains "{{ev}}"

GET {{push}}/_mock/pushes
[Options]
retry: 25
retry-interval: 200
[Query]
user_id: {{b_id}}
HTTP 200
[Captures]
delivered_at: jsonpath "$.delivered[0].at"
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[*].text" contains "sc{{run}}_a shared a story with close friends"
jsonpath "$.delivered[0].type" == "story"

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

