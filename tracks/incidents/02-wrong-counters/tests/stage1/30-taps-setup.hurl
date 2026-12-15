# Carl has liked and commented on everything already; Bob is about to tap.

POST {{host}}/users
{ "username": "t{{run}}_anna", "display_name": "anna" }
HTTP 201

POST {{host}}/users
{ "username": "t{{run}}_bob", "display_name": "bob" }
HTTP 201

POST {{host}}/users
{ "username": "t{{run}}_carl", "display_name": "carl" }
HTTP 201

# the ids of the comments are passed on to the next files as the texts of these posts
POST {{host}}/users
{ "username": "t{{run}}_notes", "display_name": "notes" }
HTTP 201

POST {{host}}/posts
X-Viewer: t{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p0: jsonpath "$.id"

POST {{host}}/posts/{{p0}}/likes
X-Viewer: t{{run}}_carl
HTTP 201

POST {{host}}/posts/{{p0}}/comments
X-Viewer: t{{run}}_carl
{ "text": "first" }
HTTP 201

POST {{host}}/posts/{{p0}}/comments
X-Viewer: t{{run}}_bob
{ "text": "second" }
HTTP 201
[Captures]
k0: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: t{{run}}_notes
{ "text": "{{k0}}" }
HTTP 201

POST {{host}}/posts
X-Viewer: t{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/posts/{{p1}}/likes
X-Viewer: t{{run}}_carl
HTTP 201

POST {{host}}/posts/{{p1}}/comments
X-Viewer: t{{run}}_carl
{ "text": "first" }
HTTP 201

POST {{host}}/posts/{{p1}}/comments
X-Viewer: t{{run}}_bob
{ "text": "second" }
HTTP 201
[Captures]
k1: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: t{{run}}_notes
{ "text": "{{k1}}" }
HTTP 201

POST {{host}}/posts
X-Viewer: t{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/posts/{{p2}}/likes
X-Viewer: t{{run}}_carl
HTTP 201

POST {{host}}/posts/{{p2}}/comments
X-Viewer: t{{run}}_carl
{ "text": "first" }
HTTP 201

POST {{host}}/posts/{{p2}}/comments
X-Viewer: t{{run}}_bob
{ "text": "second" }
HTTP 201
[Captures]
k2: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: t{{run}}_notes
{ "text": "{{k2}}" }
HTTP 201

POST {{host}}/posts
X-Viewer: t{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p3: jsonpath "$.id"

POST {{host}}/posts/{{p3}}/likes
X-Viewer: t{{run}}_carl
HTTP 201

POST {{host}}/posts/{{p3}}/comments
X-Viewer: t{{run}}_carl
{ "text": "first" }
HTTP 201

POST {{host}}/posts/{{p3}}/comments
X-Viewer: t{{run}}_bob
{ "text": "second" }
HTTP 201
[Captures]
k3: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: t{{run}}_notes
{ "text": "{{k3}}" }
HTTP 201

POST {{host}}/posts
X-Viewer: t{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p4: jsonpath "$.id"

POST {{host}}/posts/{{p4}}/likes
X-Viewer: t{{run}}_carl
HTTP 201

POST {{host}}/posts/{{p4}}/comments
X-Viewer: t{{run}}_carl
{ "text": "first" }
HTTP 201

POST {{host}}/posts/{{p4}}/comments
X-Viewer: t{{run}}_bob
{ "text": "second" }
HTTP 201
[Captures]
k4: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: t{{run}}_notes
{ "text": "{{k4}}" }
HTTP 201
