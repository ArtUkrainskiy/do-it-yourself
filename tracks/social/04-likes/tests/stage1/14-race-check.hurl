# After the race: every counter is exact and matches its list.

GET {{host}}/users/rc{{run}}_author/posts
HTTP 200
[Captures]
p1: jsonpath "$.items[?(@.text == 'race likes')].id" nth 0
p2: jsonpath "$.items[?(@.text == 'race taps')].id" nth 0
p3: jsonpath "$.items[?(@.text == 'race toggles')].id" nth 0

GET {{host}}/posts/{{p1}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 41

GET {{host}}/posts/{{p1}}/likes
[Query]
limit: 100
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p1}}/comments
[Query]
limit: 100
HTTP 200
[Captures]
top: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items" count == 21
jsonpath "$.items[0].reply_count" == 20

GET {{host}}/comments/{{top}}/replies
[Query]
limit: 100
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p2}}
X-Viewer: rc{{run}}_tap
HTTP 200
[Asserts]
jsonpath "$.like_count" == 1
jsonpath "$.liked_by_me" == true

# Each client waits for its POST before sending DELETE, so the final operation must be a DELETE.
GET {{host}}/posts/{{p3}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p3}}
X-Viewer: rc{{run}}_tog
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.liked_by_me" == false

