# Push: one per new group, with the right text, delivered within 10 s.

PUT {{push}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "np{{run}}_r", "email": "np{{run}}_r@example.com", "password": "12345678", "display_name": "R" }
HTTP 201
[Captures]
r_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "np{{run}}_a", "email": "np{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201
[Captures]
a_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "np{{run}}_b", "email": "np{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "np{{run}}_c", "email": "np{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "np{{run}}_pv", "email": "np{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201
[Captures]
pv_id: jsonpath "$.id"

PATCH {{host}}/users/np{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users/np{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/posts/{{p}}/likes
X-Viewer: np{{run}}_a
[Options]
delay: 3
HTTP 201

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[*].text" includes "np{{run}}_a liked your post"
jsonpath "$.delivered[0].type" == "like"
jsonpath "$.rejected" == 0

# b's like joins the unread group: no push. c's follow is a new group: a push
POST {{host}}/posts/{{p}}/likes
X-Viewer: np{{run}}_b
[Options]
delay: 3
HTTP 201

POST {{host}}/users/np{{run}}_r/followers
X-Viewer: np{{run}}_c
[Options]
delay: 3
HTTP 201

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 2
jsonpath "$.delivered[*].text" includes "np{{run}}_a liked your post"
jsonpath "$.delivered[*].text" includes "np{{run}}_c started following you"

# comments and replies
POST {{host}}/posts/{{p}}/comments
X-Viewer: np{{run}}_a
[Options]
delay: 3
{ "text": "hi" }
HTTP 201
[Captures]
ca: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: np{{run}}_b
[Options]
delay: 3
{ "text": "hi", "reply_to_id": "{{ca}}" }
HTTP 201
[Captures]
rb: jsonpath "$.id"

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 3
jsonpath "$.delivered[*].text" includes "np{{run}}_a liked your post"
jsonpath "$.delivered[*].text" includes "np{{run}}_c started following you"
jsonpath "$.delivered[*].text" includes "np{{run}}_a commented on your post"

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{a_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[0].text" == "np{{run}}_b replied to your comment"
jsonpath "$.delivered[0].type" == "reply"

# a request to a private account
POST {{host}}/users/np{{run}}_pv/followers
X-Viewer: np{{run}}_a
[Options]
delay: 3
HTTP 202

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{pv_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[*].text" includes "np{{run}}_a wants to follow you"
jsonpath "$.delivered[0].type" == "follow_request"

# after reading, the next like starts a new group: a new push
GET {{host}}/notifications
X-Viewer: np{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Captures]
top: jsonpath "$.items[0].updated_at"

POST {{host}}/notifications/read
X-Viewer: np{{run}}_r
{ "up_to": "{{top}}" }
HTTP 200

DELETE {{host}}/posts/{{p}}/likes
X-Viewer: np{{run}}_a
[Options]
delay: 3
HTTP 200

POST {{host}}/posts/{{p}}/likes
X-Viewer: np{{run}}_a
[Options]
delay: 3
HTTP 201

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 4
jsonpath "$.delivered[*].text" includes "np{{run}}_a liked your post"
jsonpath "$.delivered[*].text" includes "np{{run}}_c started following you"
jsonpath "$.delivered[*].text" includes "np{{run}}_a commented on your post"
jsonpath "$.delivered[*].text" includes "np{{run}}_a liked your post"
jsonpath "$.rejected" == 0

