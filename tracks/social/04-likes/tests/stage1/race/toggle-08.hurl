# like and unlike by one user, interleaved: whatever wins, the counter must match the list
GET {{host}}/users/rc{{run}}_author/posts
HTTP 200
[Captures]
p1: jsonpath "$.items[?(@.text == 'race likes')].id" nth 0
p2: jsonpath "$.items[?(@.text == 'race taps')].id" nth 0
p3: jsonpath "$.items[?(@.text == 'race toggles')].id" nth 0

POST {{host}}/posts/{{p3}}/likes
X-Viewer: rc{{run}}_tog
HTTP *
[Asserts]
status < 300

DELETE {{host}}/posts/{{p3}}/likes
X-Viewer: rc{{run}}_tog
HTTP *
[Asserts]
status < 300

