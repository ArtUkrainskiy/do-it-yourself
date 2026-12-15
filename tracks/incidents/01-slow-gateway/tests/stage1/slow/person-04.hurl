# One of 24 people at the same moment: a like, a comment, some reading. Every answer within a second.

POST {{host}}/users
{ "username": "s{{run}}_4", "display_name": "4" }
HTTP 201

GET {{host}}/users/s{{run}}_anna/posts
HTTP 200
[Captures]
p: jsonpath "$.items[0].id"

POST {{host}}/posts/{{p}}/likes
X-Viewer: s{{run}}_4
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/comments
X-Viewer: s{{run}}_4
{ "text": "wow" }
HTTP 201
[Asserts]
duration < 1000

GET {{host}}/users/user_4
HTTP 200
[Asserts]
duration < 1000

GET {{host}}/posts/{{p}}/comments
HTTP 200
[Asserts]
duration < 1000
