# Comments and replies: threads one level deep, reply_to, order, cursor, counters, validation.

POST {{host}}/users
{ "username": "cm{{run}}_a", "email": "cm{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "cm{{run}}_b", "email": "cm{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "cm{{run}}_c", "email": "cm{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "cm{{run}}_pv", "email": "cm{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201

PATCH {{host}}/users/cm{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "cm{{run}}_out", "email": "cm{{run}}_out@example.com", "password": "12345678", "display_name": "OUT" }
HTTP 201

POST {{host}}/users/cm{{run}}_a/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/users/cm{{run}}_a/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/users/cm{{run}}_pv/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
q: jsonpath "$.id"

POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_b
[Options]
delay: 3
{ "text": "first!" }
HTTP 201
[Captures]
first: jsonpath "$.id"
[Asserts]
jsonpath "$.post_id" == "{{p}}"
jsonpath "$.thread_id" == null
jsonpath "$.reply_to" == null
jsonpath "$.deleted" == false
jsonpath "$.author.username" == "cm{{run}}_b"
jsonpath "$.text" == "first!"
jsonpath "$.reply_count" == 0
jsonpath "$.created_at" isString

POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_c
[Options]
delay: 3
{ "text": "second" }
HTTP 201
[Captures]
second: jsonpath "$.id"

# a reply to a top-level comment, and a reply to that reply: both in the first thread
POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_a
[Options]
delay: 3
{ "text": "thanks", "reply_to_id": "{{first}}" }
HTTP 201
[Captures]
r1: jsonpath "$.id"
[Asserts]
jsonpath "$.thread_id" == "{{first}}"
jsonpath "$.reply_to.username" == "cm{{run}}_b"

POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_c
[Options]
delay: 3
{ "text": "agree", "reply_to_id": "{{r1}}" }
HTTP 201
[Captures]
r2: jsonpath "$.id"
[Asserts]
jsonpath "$.thread_id" == "{{first}}"
jsonpath "$.reply_to.username" == "cm{{run}}_a"

# top-level comments oldest first, with reply_count; replies oldest first
GET {{host}}/posts/{{p}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{first}}"
jsonpath "$.items[1].id" == "{{second}}"
jsonpath "$.items[0].reply_count" == 2
jsonpath "$.items[1].reply_count" == 0

GET {{host}}/comments/{{first}}/replies
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{r1}}"
jsonpath "$.items[1].id" == "{{r2}}"
jsonpath "$.items[1].thread_id" == "{{first}}"

GET {{host}}/comments/{{second}}/replies
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# the post counts every comment, replies included
GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 4

GET {{host}}/users/cm{{run}}_a/posts
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id == '{{p}}')].comment_count" nth 0 == 4

# a reply is not a thread
GET {{host}}/comments/{{r1}}/replies
HTTP 404

GET {{host}}/comments/00000000-0000-0000-0000-000000000000/replies
HTTP 404

GET {{host}}/comments/nope/replies
HTTP 404

# pages
POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_b
[Options]
delay: 3
{ "text": "third" }
HTTP 201
[Captures]
third: jsonpath "$.id"

GET {{host}}/posts/{{p}}/comments
[Query]
limit: 2
HTTP 200
[Captures]
cc: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/posts/{{p}}/comments
[Query]
limit: 2
cursor: {{cc}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{third}}"
jsonpath "$.next_cursor" == null

POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_c
[Options]
delay: 3
{ "text": "one more", "reply_to_id": "{{first}}" }
HTTP 201
[Captures]
r3: jsonpath "$.id"

GET {{host}}/comments/{{first}}/replies
[Query]
limit: 2
HTTP 200
[Captures]
rc: jsonpath "$.next_cursor"

GET {{host}}/comments/{{first}}/replies
[Query]
limit: 2
cursor: {{rc}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{r3}}"

# validation
POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_b
[Options]
delay: 3
{ "text": "" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.text" exists

POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_b
[Options]
delay: 3
{ "text": "   " }
HTTP 422

POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_b
[Options]
delay: 3
{ "text": "жжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжж" }
HTTP 422

POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_b
[Options]
delay: 3
{ "text": "жжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжж" }
HTTP 201

# reply_to_id must be a comment of this post
POST {{host}}/posts/{{p2}}/comments
X-Viewer: cm{{run}}_b
[Options]
delay: 3
{ "text": "wrong post", "reply_to_id": "{{first}}" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.reply_to_id" exists

POST {{host}}/posts/{{p}}/comments
X-Viewer: cm{{run}}_b
{ "text": "x", "reply_to_id": "nope" }
HTTP 422

# a viewer is required; a post you may not see cannot be read or commented
POST {{host}}/posts/{{p}}/comments
{ "text": "x" }
HTTP 401

POST {{host}}/posts/{{q}}/comments
X-Viewer: cm{{run}}_out
[Options]
delay: 3
{ "text": "x" }
HTTP 404

GET {{host}}/posts/{{q}}/comments
X-Viewer: cm{{run}}_out
HTTP 404

GET {{host}}/posts/{{q}}/comments
HTTP 404

# the author of the first comment is deleted: it becomes a placeholder (it has replies), replies to it lose reply_to
DELETE {{host}}/users/cm{{run}}_b
HTTP 200

GET {{host}}/posts/{{p}}/comments
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{first}}"
jsonpath "$.items[0].deleted" == true
jsonpath "$.items[0].text" == null
jsonpath "$.items[0].author" == null
jsonpath "$.items[0].reply_count" == 3

GET {{host}}/comments/{{first}}/replies
HTTP 200
[Asserts]
jsonpath "$.items[0].reply_to" == null

# b's comments do not count: first, third and the 1000-letter one
GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 4

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 7

GET {{host}}/posts/{{p}}/comments
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].deleted" == false
jsonpath "$.items[0].text" == "first!"

