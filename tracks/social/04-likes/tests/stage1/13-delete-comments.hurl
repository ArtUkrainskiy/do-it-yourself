# Deleting comments: who may, placeholders while a thread has replies, deleted users' comments.

POST {{host}}/users
{ "username": "dc{{run}}_a", "email": "dc{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "dc{{run}}_b", "email": "dc{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "dc{{run}}_c", "email": "dc{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201
[Captures]
c_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "dc{{run}}_x", "email": "dc{{run}}_x@example.com", "password": "12345678", "display_name": "X" }
HTTP 201

POST {{host}}/users/dc{{run}}_a/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: dc{{run}}_b
[Options]
delay: 3
{ "text": "top one" }
HTTP 201
[Captures]
t1: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: dc{{run}}_c
[Options]
delay: 3
{ "text": "top two" }
HTTP 201
[Captures]
t2: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: dc{{run}}_c
[Options]
delay: 3
{ "text": "reply", "reply_to_id": "{{t1}}" }
HTTP 201
[Captures]
r1: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: dc{{run}}_b
[Options]
delay: 3
{ "text": "reply to reply", "reply_to_id": "{{r1}}" }
HTTP 201
[Captures]
r2: jsonpath "$.id"

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 4

# only the comment's author or the post's author may delete
DELETE {{host}}/comments/{{t1}}
X-Viewer: dc{{run}}_x
HTTP 403

DELETE {{host}}/comments/{{t1}}
HTTP 401

# the post's author deletes someone else's comment; a gone comment is 404
DELETE {{host}}/comments/{{t2}}
X-Viewer: dc{{run}}_a
HTTP 204

DELETE {{host}}/comments/{{t2}}
X-Viewer: dc{{run}}_a
HTTP 404

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 3

# t1 has replies: it stays as a placeholder, and it cannot be answered
DELETE {{host}}/comments/{{t1}}
X-Viewer: dc{{run}}_b
HTTP 204

GET {{host}}/posts/{{p}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{t1}}"
jsonpath "$.items[0].deleted" == true
jsonpath "$.items[0].text" == null
jsonpath "$.items[0].reply_count" == 2

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 2

DELETE {{host}}/comments/{{t1}}
X-Viewer: dc{{run}}_b
HTTP 404

POST {{host}}/posts/{{p}}/comments
X-Viewer: dc{{run}}_c
[Options]
delay: 3
{ "text": "to a placeholder", "reply_to_id": "{{t1}}" }
HTTP 422

# a deleted reply disappears; reply_to of the next one still names its author
DELETE {{host}}/comments/{{r1}}
X-Viewer: dc{{run}}_c
HTTP 204

GET {{host}}/comments/{{t1}}/replies
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{r2}}"
jsonpath "$.items[0].reply_to.username" == "dc{{run}}_c"

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 1

# the last reply goes: the placeholder goes too
DELETE {{host}}/comments/{{r2}}
X-Viewer: dc{{run}}_b
HTTP 204

GET {{host}}/posts/{{p}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/comments/{{t1}}/replies
HTTP 404

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 0

# a deleted user's thread: a placeholder while it has replies, back on restore
POST {{host}}/posts/{{p}}/comments
X-Viewer: dc{{run}}_c
[Options]
delay: 3
{ "text": "by c" }
HTTP 201
[Captures]
t3: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: dc{{run}}_b
[Options]
delay: 3
{ "text": "by b", "reply_to_id": "{{t3}}" }
HTTP 201
[Captures]
r3: jsonpath "$.id"

DELETE {{host}}/users/dc{{run}}_c
HTTP 200

GET {{host}}/posts/{{p}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{t3}}"
jsonpath "$.items[0].deleted" == true

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 1

DELETE {{host}}/comments/{{t3}}
X-Viewer: dc{{run}}_a
HTTP 404

POST {{host}}/users/deleted/{{c_id}}/restore
HTTP 200

GET {{host}}/posts/{{p}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{t3}}"
jsonpath "$.items[0].deleted" == false

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 2

# b blocks x: for x, b's reply is gone (not listed); counters ignore blocks
PUT {{host}}/users/dc{{run}}_b/blocks/dc{{run}}_x
X-Viewer: dc{{run}}_b
HTTP 204

GET {{host}}/comments/{{t3}}/replies
X-Viewer: dc{{run}}_x
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/comments/{{t3}}/replies
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{r3}}"

GET {{host}}/posts/{{p}}/comments
X-Viewer: dc{{run}}_x
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{t3}}"
jsonpath "$.items[0].reply_count" == 1

GET {{host}}/posts/{{p}}
X-Viewer: dc{{run}}_x
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 2

DELETE {{host}}/comments/{{r3}}
X-Viewer: dc{{run}}_x
HTTP 404

