# {{host}} is 2.3, {{host2}} is 2.4: a person comes to one of them, their friends to the other one.
POST {{host}}/users
{ "username": "v{{run}}_anna", "display_name": "anna" }
HTTP 201

# a post through the old version
POST {{host}}/posts
X-Viewer: v{{run}}_anna
{ "text": "from the old app" }
HTTP 201
[Captures]
p: jsonpath "$.id"
created: jsonpath "$.created_at"

# a few seconds are fine
GET {{host2}}/posts/{{p}}
[Options]
retry: 10
retry-interval: 500ms
HTTP 200
[Asserts]
jsonpath "$.last_activity_at" == "{{created}}"

POST {{host2}}/posts
X-Viewer: v{{run}}_anna
{ "text": "from the new app" }
HTTP 201
[Captures]
p2: jsonpath "$.id"

GET {{host2}}/posts/active
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{p2}}"
jsonpath "$.items[1].id" == "{{p}}"

# a comment through the old version, on a post of the old and on one of the new one
POST {{host}}/posts/{{p2}}/comments
X-Viewer: user_5
{ "text": "nice" }
HTTP 201
[Captures]
c2: jsonpath "$.created_at"

POST {{host}}/posts/{{p}}/comments
X-Viewer: user_5
{ "text": "nice" }
HTTP 201
[Captures]
c1: jsonpath "$.created_at"

GET {{host2}}/posts/active
[Options]
retry: 10
retry-interval: 500ms
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{p}}"
jsonpath "$.items[0].last_activity_at" == "{{c1}}"
jsonpath "$.items[0].comment_count" == 1
jsonpath "$.items[1].id" == "{{p2}}"
jsonpath "$.items[1].last_activity_at" == "{{c2}}"

# and the other way round: the old version reads what the new one has written
POST {{host2}}/posts/{{p}}/comments
X-Viewer: user_6
{ "text": "wow" }
HTTP 201

GET {{host}}/posts/{{p}}
HTTP 200
[Asserts]
jsonpath "$.comment_count" == 2
