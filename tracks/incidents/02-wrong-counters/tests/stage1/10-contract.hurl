# One request at a time, by turns to the two copies of the service.

POST {{host}}/users
{ "username": "c{{run}}_anna", "display_name": "anna" }
HTTP 201

POST {{host}}/users
{ "username": "c{{run}}_bob", "display_name": "bob" }
HTTP 201

POST {{host}}/users
{ "username": "c{{run}}_carl", "display_name": "carl" }
HTTP 201

POST {{host}}/posts
X-Viewer: c{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/posts/{{p}}/likes
X-Viewer: c{{run}}_bob
HTTP 201
[Asserts]
jsonpath "$.like_count" == 1

POST {{host2}}/posts/{{p}}/likes
X-Viewer: c{{run}}_bob
HTTP 200
[Asserts]
jsonpath "$.like_count" == 1

POST {{host2}}/posts/{{p}}/likes
X-Viewer: c{{run}}_carl
HTTP 201
[Asserts]
jsonpath "$.like_count" == 2

POST {{host}}/posts/{{p}}/likes
X-Viewer: c{{run}}_anna
HTTP 201
[Asserts]
jsonpath "$.like_count" == 3

GET {{host}}/posts/{{p}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "c{{run}}_bob"
jsonpath "$.items[2].username" == "c{{run}}_anna"

DELETE {{host}}/posts/{{p}}/likes
X-Viewer: c{{run}}_carl
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2

DELETE {{host2}}/posts/{{p}}/likes
X-Viewer: c{{run}}_carl
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2

POST {{host}}/posts/{{p}}/comments
X-Viewer: c{{run}}_bob
{ "text": "nice" }
HTTP 201
[Captures]
k1: jsonpath "$.id"
[Asserts]
jsonpath "$.author" == "c{{run}}_bob"

POST {{host2}}/posts/{{p}}/comments
X-Viewer: c{{run}}_carl
{ "text": "wow" }
HTTP 201
[Captures]
k2: jsonpath "$.id"

DELETE {{host}}/comments/{{k1}}
X-Viewer: c{{run}}_carl
HTTP 403

DELETE {{host}}/comments/{{k1}}
X-Viewer: c{{run}}_bob
HTTP 204

DELETE {{host2}}/comments/{{k1}}
X-Viewer: c{{run}}_bob
HTTP 404

GET {{host2}}/posts/{{p}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 2

GET {{host2}}/posts/{{p}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host2}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2
jsonpath "$.comment_count" == 1

GET {{host}}/users/c{{run}}_anna
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 1
jsonpath "$.likes_received" == 2

POST {{host}}/posts
X-Viewer: c{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/posts/{{p2}}/likes
X-Viewer: c{{run}}_bob
HTTP 201

GET {{host2}}/users/c{{run}}_anna
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 2
jsonpath "$.likes_received" == 3

POST {{host}}/posts/{{p}}/likes
HTTP 401

POST {{host}}/posts/00000000-0000-0000-0000-000000000000/likes
X-Viewer: c{{run}}_bob
HTTP 404

POST {{host}}/posts/{{p}}/comments
X-Viewer: c{{run}}_bob
{ "text": " " }
HTTP 422
