# Counted once.

GET {{host}}/users/t{{run}}_anna/posts
HTTP 200
[Captures]
p0: jsonpath "$.items[4].id"
p1: jsonpath "$.items[3].id"
p2: jsonpath "$.items[2].id"
p3: jsonpath "$.items[1].id"
p4: jsonpath "$.items[0].id"

GET {{host}}/posts/{{p0}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/posts/{{p0}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/posts/{{p0}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2
jsonpath "$.comment_count" == 1

GET {{host}}/posts/{{p1}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/posts/{{p1}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/posts/{{p1}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2
jsonpath "$.comment_count" == 1

GET {{host}}/posts/{{p2}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/posts/{{p2}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/posts/{{p2}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 2
jsonpath "$.comment_count" == 1

GET {{host}}/posts/{{p3}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p3}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/posts/{{p3}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 1

GET {{host}}/posts/{{p4}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p4}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/posts/{{p4}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.comment_count" == 1

GET {{host}}/users/t{{run}}_anna
HTTP 200
[Asserts]
jsonpath "$.likes_received" == 6
