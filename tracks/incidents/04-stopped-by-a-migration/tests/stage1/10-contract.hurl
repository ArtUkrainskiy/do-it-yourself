# The new version ({{host2}}) after a quiet night. The database is fresh, nobody else is here.

# somebody has commented on post 300000 a minute before the release: an old post is at the top again
GET {{host2}}/posts/active
HTTP 200
[Asserts]
jsonpath "$.items" count == 20
jsonpath "$.items[0].id" == "06f4c3f6-5d24-9084-6452-0746a69a4191"
jsonpath "$.items[0].text" startsWith "post number 300000"

GET {{host2}}/posts/06f4c3f6-5d24-9084-6452-0746a69a4191/comments
HTTP 200
[Captures]
found: jsonpath "$.items[3].created_at"

GET {{host2}}/posts/06f4c3f6-5d24-9084-6452-0746a69a4191
HTTP 200
[Asserts]
jsonpath "$.last_activity_at" == "{{found}}"

# an old post with four comments
GET {{host2}}/posts/76708b08-835f-cbce-1b51-ed868441b730/comments
HTTP 200
[Captures]
last: jsonpath "$.items[3].created_at"
[Asserts]
jsonpath "$.items" count == 4

GET {{host2}}/posts/76708b08-835f-cbce-1b51-ed868441b730
HTTP 200
[Asserts]
jsonpath "$.last_activity_at" == "{{last}}"

# an old post without comments
GET {{host2}}/posts/9c5dac0e-d2a4-78ad-9c17-19f01a840b11
HTTP 200
[Captures]
created: jsonpath "$.created_at"
[Asserts]
jsonpath "$.last_activity_at" == "{{created}}"

POST {{host2}}/users
{ "username": "c{{run}}_anna", "display_name": "anna" }
HTTP 201

POST {{host2}}/users
{ "username": "c{{run}}_anna", "display_name": "anna" }
HTTP 409

POST {{host2}}/posts
X-Viewer: c{{run}}_anna
{ "text": "the first one" }
HTTP 201
[Captures]
p1: jsonpath "$.id"
p1_created: jsonpath "$.created_at"
[Asserts]
jsonpath "$.author" == "c{{run}}_anna"
jsonpath "$.comment_count" == 0
jsonpath "$.last_activity_at" == "{{p1_created}}"

POST {{host2}}/posts
X-Viewer: c{{run}}_anna
{ "text": "the second one" }
HTTP 201
[Captures]
p2: jsonpath "$.id"

GET {{host2}}/posts/active
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{p2}}"
jsonpath "$.items[1].id" == "{{p1}}"

# a comment brings the first one back, a like does not
POST {{host2}}/posts/{{p1}}/comments
X-Viewer: user_5
{ "text": "nice" }
HTTP 201
[Captures]
c1: jsonpath "$.created_at"

POST {{host2}}/posts/{{p2}}/likes
X-Viewer: user_5
HTTP 201
[Asserts]
jsonpath "$.like_count" == 1

POST {{host2}}/posts/{{p2}}/likes
X-Viewer: user_5
HTTP 200
[Asserts]
jsonpath "$.like_count" == 1

GET {{host2}}/posts/active
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{p1}}"
jsonpath "$.items[0].last_activity_at" == "{{c1}}"
jsonpath "$.items[0].comment_count" == 1
jsonpath "$.items[1].id" == "{{p2}}"

GET {{host2}}/users/c{{run}}_anna/posts
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{p2}}"

POST {{host2}}/posts
{ "text": "who am I" }
HTTP 401

POST {{host2}}/posts/{{p1}}/comments
X-Viewer: user_5
{ "text": " " }
HTTP 422

GET {{host2}}/posts/00000000-0000-0000-0000-000000000000
HTTP 404
