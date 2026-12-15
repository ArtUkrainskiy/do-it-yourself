# The gateway answers 503 to everything, then it is back.

PUT {{push}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "d{{run}}_anna", "display_name": "Anna" }
HTTP 201
[Captures]
anna: jsonpath "$.id"

POST {{host}}/users
{ "username": "d{{run}}_b", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "d{{run}}_c", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "d{{run}}_d", "display_name": "D" }
HTTP 201

POST {{host}}/users
{ "username": "d{{run}}_e", "display_name": "E" }
HTTP 201

POST {{host}}/users
{ "username": "d{{run}}_f", "display_name": "F" }
HTTP 201

POST {{host}}/posts
X-Viewer: d{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p: jsonpath "$.id"

PUT {{push}}/_mock/mode
{ "down": true }
HTTP 200

POST {{host}}/posts/{{p}}/likes
X-Viewer: d{{run}}_b
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/likes
X-Viewer: d{{run}}_c
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/likes
X-Viewer: d{{run}}_d
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/likes
X-Viewer: d{{run}}_e
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/likes
X-Viewer: d{{run}}_f
HTTP 201
[Asserts]
duration < 1000

# a few seconds later: nothing is delivered, the app works
GET {{host}}/notifications
X-Viewer: d{{run}}_anna
[Options]
delay: 6s
HTTP 200
[Asserts]
duration < 1000
jsonpath "$.items" count == 5

GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 0

PUT {{push}}/_mock/mode
{}
HTTP 200

GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
retry: 120
retry-interval: 500ms
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 5
