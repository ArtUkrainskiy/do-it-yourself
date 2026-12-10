# Who liked a post: newest first, cursor, deleted and hidden users.

POST {{host}}/users
{ "username": "lr{{run}}_a", "email": "lr{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "lr{{run}}_l1", "email": "lr{{run}}_l1@example.com", "password": "12345678", "display_name": "L1" }
HTTP 201

POST {{host}}/users
{ "username": "lr{{run}}_l2", "email": "lr{{run}}_l2@example.com", "password": "12345678", "display_name": "L2" }
HTTP 201
[Captures]
l2_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "lr{{run}}_l3", "email": "lr{{run}}_l3@example.com", "password": "12345678", "display_name": "L3" }
HTTP 201

POST {{host}}/users
{ "username": "lr{{run}}_l4", "email": "lr{{run}}_l4@example.com", "password": "12345678", "display_name": "L4" }
HTTP 201

POST {{host}}/users
{ "username": "lr{{run}}_v", "email": "lr{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "lr{{run}}_pv", "email": "lr{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201

PATCH {{host}}/users/lr{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users/lr{{run}}_a/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/users/lr{{run}}_pv/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
q: jsonpath "$.id"

POST {{host}}/posts/{{p}}/likes
X-Viewer: lr{{run}}_l1
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{p}}/likes
X-Viewer: lr{{run}}_l2
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{p}}/likes
X-Viewer: lr{{run}}_l3
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

POST {{host}}/posts/{{p}}/likes
X-Viewer: lr{{run}}_l4
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

# newest like first (ties: username desc)
GET {{host}}/posts/{{p}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].username" == "lr{{run}}_l4"
jsonpath "$.items[1].username" == "lr{{run}}_l3"
jsonpath "$.items[2].username" == "lr{{run}}_l2"
jsonpath "$.items[3].username" == "lr{{run}}_l1"

GET {{host}}/posts/{{p}}/likes
HTTP 200
[Asserts]
jsonpath "$.items[0].liked_at" isString
jsonpath "$.items[0].display_name" == "L4"

GET {{host}}/posts/{{p}}/likes
[Query]
limit: 3
HTTP 200
[Captures]
c1: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/{{p}}/likes
[Query]
limit: 3
cursor: {{c1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "lr{{run}}_l1"

# an unlike and a new like move the user to the top
DELETE {{host}}/posts/{{p}}/likes
X-Viewer: lr{{run}}_l1
HTTP 200
[Asserts]
jsonpath "$.liked_by_me" == false

POST {{host}}/posts/{{p}}/likes
X-Viewer: lr{{run}}_l1
HTTP 201
[Asserts]
jsonpath "$.liked_by_me" == true

GET {{host}}/posts/{{p}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].username" == "lr{{run}}_l1"
jsonpath "$.items[1].username" == "lr{{run}}_l4"
jsonpath "$.items[2].username" == "lr{{run}}_l3"
jsonpath "$.items[3].username" == "lr{{run}}_l2"

# deleted users are not listed and not counted
DELETE {{host}}/users/lr{{run}}_l2
HTTP 200

GET {{host}}/posts/{{p}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "lr{{run}}_l1"
jsonpath "$.items[1].username" == "lr{{run}}_l4"
jsonpath "$.items[2].username" == "lr{{run}}_l3"

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 3
jsonpath "$.comment_count" == 0

POST {{host}}/users/deleted/{{l2_id}}/restore
HTTP 200

GET {{host}}/posts/{{p}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].username" == "lr{{run}}_l1"
jsonpath "$.items[1].username" == "lr{{run}}_l4"
jsonpath "$.items[2].username" == "lr{{run}}_l3"
jsonpath "$.items[3].username" == "lr{{run}}_l2"

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 4
jsonpath "$.comment_count" == 0

# l3 blocks v: v does not see l3 in the list, the counter is the same for everyone
PUT {{host}}/users/lr{{run}}_l3/blocks/lr{{run}}_v
X-Viewer: lr{{run}}_l3
HTTP 204

GET {{host}}/posts/{{p}}/likes
X-Viewer: lr{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "lr{{run}}_l1"
jsonpath "$.items[1].username" == "lr{{run}}_l4"
jsonpath "$.items[2].username" == "lr{{run}}_l2"

GET {{host}}/posts/{{p}}
X-Viewer: lr{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.like_count" == 4
jsonpath "$.comment_count" == 0

# a private account's post: its likes are as closed as the post
GET {{host}}/posts/{{q}}/likes
HTTP 404

GET {{host}}/posts/{{p}}/likes
[Query]
limit: 0
HTTP 422

GET {{host}}/posts/{{p}}/likes
[Query]
cursor: broken
HTTP 422

