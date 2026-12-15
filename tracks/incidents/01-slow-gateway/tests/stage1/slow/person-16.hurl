# One of 24 people at the same moment: a like, a comment, some reading. Every answer within a second.

POST {{host}}/users
{ "username": "s{{run}}_16", "display_name": "16" }
HTTP 201

GET {{host}}/users/s{{run}}_anna/posts
HTTP 200
[Captures]
p: jsonpath "$.items[0].id"

POST {{host}}/posts/{{p}}/likes
X-Viewer: s{{run}}_16
HTTP 201
[Asserts]
duration < 1000

POST {{host}}/posts/{{p}}/comments
X-Viewer: s{{run}}_16
{ "text": "wow" }
HTTP 201
[Asserts]
duration < 1000

GET {{host}}/users/user_16
HTTP 200
[Asserts]
duration < 1000

GET {{host}}/posts/{{p}}/comments
HTTP 200
[Asserts]
duration < 1000
