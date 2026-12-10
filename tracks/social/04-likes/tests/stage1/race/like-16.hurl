# rc{{run}}_u16: like twice, comment, reply — at the same time as everyone else
GET {{host}}/users/rc{{run}}_author/posts
HTTP 200
[Captures]
p1: jsonpath "$.items[?(@.text == 'race likes')].id" nth 0
p2: jsonpath "$.items[?(@.text == 'race taps')].id" nth 0
p3: jsonpath "$.items[?(@.text == 'race toggles')].id" nth 0

GET {{host}}/posts/{{p1}}/comments
HTTP 200
[Captures]
top: jsonpath "$.items[0].id"

POST {{host}}/posts/{{p1}}/likes
X-Viewer: rc{{run}}_u16
HTTP *
[Asserts]
status < 300

POST {{host}}/posts/{{p1}}/likes
X-Viewer: rc{{run}}_u16
HTTP *
[Asserts]
status < 300

POST {{host}}/posts/{{p1}}/comments
X-Viewer: rc{{run}}_u16
{ "text": "comment 16" }
HTTP 201

POST {{host}}/posts/{{p1}}/comments
X-Viewer: rc{{run}}_u16
{ "text": "reply 16", "reply_to_id": "{{top}}" }
HTTP 201

