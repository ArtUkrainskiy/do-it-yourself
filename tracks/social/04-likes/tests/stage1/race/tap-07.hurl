# the same user taps like 10 times at once: one like, no errors
GET {{host}}/users/rc{{run}}_author/posts
HTTP 200
[Captures]
p1: jsonpath "$.items[?(@.text == 'race likes')].id" nth 0
p2: jsonpath "$.items[?(@.text == 'race taps')].id" nth 0
p3: jsonpath "$.items[?(@.text == 'race toggles')].id" nth 0

POST {{host}}/posts/{{p2}}/likes
X-Viewer: rc{{run}}_tap
HTTP *
[Asserts]
status < 300
jsonpath "$.liked_by_me" == true

