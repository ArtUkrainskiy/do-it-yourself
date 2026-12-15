# The gateway is down, five pushes are waiting for it. Then the process is killed.

PUT {{push}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "k{{run}}_anna", "display_name": "Anna" }
HTTP 201

POST {{host}}/users
{ "username": "k{{run}}_b", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "k{{run}}_c", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "k{{run}}_d", "display_name": "D" }
HTTP 201

POST {{host}}/users
{ "username": "k{{run}}_e", "display_name": "E" }
HTTP 201

POST {{host}}/users
{ "username": "k{{run}}_f", "display_name": "F" }
HTTP 201

POST {{host}}/posts
X-Viewer: k{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p: jsonpath "$.id"

PUT {{push}}/_mock/mode
{ "down": true }
HTTP 200

POST {{host}}/posts/{{p}}/likes
X-Viewer: k{{run}}_b
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/likes
X-Viewer: k{{run}}_c
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/likes
X-Viewer: k{{run}}_d
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/likes
X-Viewer: k{{run}}_e
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/likes
X-Viewer: k{{run}}_f
HTTP 201
[Asserts]
duration < 1000
