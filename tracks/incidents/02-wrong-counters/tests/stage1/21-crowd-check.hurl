# Every number equals the length of its list.

GET {{host}}/users/s{{run}}_anna/posts
HTTP 200
[Captures]
p0: jsonpath "$.items[19].id"
p1: jsonpath "$.items[18].id"
p2: jsonpath "$.items[17].id"
p3: jsonpath "$.items[16].id"
p4: jsonpath "$.items[15].id"
p5: jsonpath "$.items[14].id"
p6: jsonpath "$.items[13].id"
p7: jsonpath "$.items[12].id"
p8: jsonpath "$.items[11].id"
p9: jsonpath "$.items[10].id"
p10: jsonpath "$.items[9].id"
p11: jsonpath "$.items[8].id"
p12: jsonpath "$.items[7].id"
p13: jsonpath "$.items[6].id"
p14: jsonpath "$.items[5].id"
p15: jsonpath "$.items[4].id"
p16: jsonpath "$.items[3].id"
p17: jsonpath "$.items[2].id"
p18: jsonpath "$.items[1].id"
p19: jsonpath "$.items[0].id"

GET {{host}}/posts/{{p0}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p0}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p0}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 20

GET {{host}}/posts/{{p1}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p1}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p1}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 20

GET {{host}}/posts/{{p2}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p2}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p2}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 20

GET {{host}}/posts/{{p3}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/{{p3}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p3}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 20

GET {{host}}/posts/{{p4}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/{{p4}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p4}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 20

GET {{host}}/posts/{{p5}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p5}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p5}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p6}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p6}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p6}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p7}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p7}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p7}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p8}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p8}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p8}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p9}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p9}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p9}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p10}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p10}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p10}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p11}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p11}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p11}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p12}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p12}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p12}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p13}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p13}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p13}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p14}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p14}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p14}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p15}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p15}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p15}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p16}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p16}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p16}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p17}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p17}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p17}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p18}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p18}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p18}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host}}/posts/{{p19}}/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host}}/posts/{{p19}}/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts/{{p19}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 20
jsonpath "$.comment_count" == 0

GET {{host2}}/users/s{{run}}_anna
HTTP 200
[Asserts]
jsonpath "$.likes_received" == 380
