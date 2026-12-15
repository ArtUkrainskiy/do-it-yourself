# The gateway is healthy: everything works as before the repair.

PUT {{push}}/_mock/mode
{}
HTTP 200

# Five authors from before the incident: their notifications are history, the runner has restarted the gateway together
# with your service, so it must have nothing for them. If this fails, your service is pushing old notifications to real
# phones. Repair it, then go back to the old data: ./poly app reset
GET {{push}}/_mock/pushes?user_id=e1d3b2fc-3a15-d9a9-e6e0-b0b2a0800c8e
[Options]
delay: 2s
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

GET {{push}}/_mock/pushes?user_id=dc0c113b-8001-7ebf-9e77-6de97bee87db
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

GET {{push}}/_mock/pushes?user_id=3eed93a2-8e79-52d8-db97-c649ba74a531
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

GET {{push}}/_mock/pushes?user_id=d6f5a14c-b9fe-816b-3bbe-fb3c71e38043
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

GET {{push}}/_mock/pushes?user_id=0f8f84c1-8bfd-5244-ed97-6f63924a8a0e
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

POST {{host}}/users
{ "username": "c{{run}}_anna", "display_name": "Anna" }
HTTP 201
[Captures]
anna: jsonpath "$.id"

POST {{host}}/users
{ "username": "c{{run}}_bob", "display_name": "Bob" }
HTTP 201
[Captures]
bob: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: c{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p: jsonpath "$.id"

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.author" == "c{{run}}_anna"
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 0

POST {{host}}/posts/{{p}}/likes
X-Viewer: c{{run}}_bob
HTTP 201
[Asserts]
jsonpath "$.like_count" == 1

# the second like changes nothing
POST {{host}}/posts/{{p}}/likes
X-Viewer: c{{run}}_bob
HTTP 200
[Asserts]
jsonpath "$.like_count" == 1

POST {{host}}/posts/{{p}}/comments
X-Viewer: c{{run}}_bob
{ "text": "nice" }
HTTP 201
[Asserts]
jsonpath "$.author" == "c{{run}}_bob"

# an unlike and a new like: no second notification, no second push
DELETE {{host}}/posts/{{p}}/likes
X-Viewer: c{{run}}_bob
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0

POST {{host}}/posts/{{p}}/likes
X-Viewer: c{{run}}_bob
HTTP 201

# nobody is told about their own actions
POST {{host}}/posts/{{p}}/likes
X-Viewer: c{{run}}_anna
HTTP 201
[Asserts]
jsonpath "$.like_count" == 2

GET {{host}}/notifications
X-Viewer: c{{run}}_anna
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].kind" == "comment"
jsonpath "$.items[1].kind" == "like"
jsonpath "$.items[1].actor" == "c{{run}}_bob"
jsonpath "$.items[1].post_id" == "{{p}}"

GET {{host}}/users/c{{run}}_anna
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 1
jsonpath "$.likes_received" == 2

# the pushes, within 10 s

GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
retry: 20
retry-interval: 500ms
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 2
jsonpath "$.delivered[*].text" contains "Bob liked your post"
jsonpath "$.delivered[*].text" contains "Bob commented on your post"

# … and no more of them later

GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
delay: 2s
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 2

GET {{push}}/_mock/pushes?user_id={{bob}}
[Options]
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

# errors
POST {{host}}/posts/{{p}}/likes
HTTP 401

POST {{host}}/posts/00000000-0000-0000-0000-000000000000/likes
X-Viewer: c{{run}}_bob
HTTP 404

POST {{host}}/posts/{{p}}/comments
X-Viewer: c{{run}}_bob
{ "text": " " }
HTTP 422
