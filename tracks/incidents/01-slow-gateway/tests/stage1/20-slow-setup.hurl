# An author and their post; from here on the gateway answers in 3 s.

PUT {{push}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "s{{run}}_anna", "display_name": "Anna" }
HTTP 201

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p: jsonpath "$.id"

PUT {{push}}/_mock/mode
{ "delay_ms": 3000 }
HTTP 200
