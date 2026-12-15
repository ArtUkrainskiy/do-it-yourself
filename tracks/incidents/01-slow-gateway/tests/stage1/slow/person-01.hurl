# One of 24 people at the same moment: a like, some reading. Every answer within a second.

POST {{host}}/users
{ "username": "s{{run}}_1", "display_name": "1" }
HTTP 201

GET {{host}}/users/s{{run}}_anna/posts
HTTP 200
[Captures]
p: jsonpath "$.items[0].id"

POST {{host}}/posts/{{p}}/likes
X-Viewer: s{{run}}_1
HTTP 201
[Asserts]
duration < 1000

GET {{host}}/users/user_1
HTTP 200
[Asserts]
duration < 1000

GET {{host}}/posts/{{p}}/comments
HTTP 200
[Asserts]
duration < 1000
