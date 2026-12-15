# The gateway takes 4 s to answer; the process is killed while it waits for the answer.

PUT {{push}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "i{{run}}_anna", "display_name": "Anna" }
HTTP 201
[Captures]
anna: jsonpath "$.id"

POST {{host}}/users
{ "username": "i{{run}}_bob", "display_name": "Bob" }
HTTP 201

POST {{host}}/posts
X-Viewer: i{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p: jsonpath "$.id"

PUT {{push}}/_mock/mode
{ "delay_ms": 4000 }
HTTP 200

POST {{host}}/posts/{{p}}/likes
X-Viewer: i{{run}}_bob
HTTP 201
[Asserts]
duration < 1000

# the attempt has started
GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
retry: 20
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$.attempts" >= 1
