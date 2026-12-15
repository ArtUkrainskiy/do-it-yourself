# One of 20 people at the same moment, half of them on the second copy of the service. They like and comment on five
# posts, every second one takes the like of two of them back. Then everyone likes the other 15 posts.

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

POST {{host2}}/posts/{{p0}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p0}}/comments
X-Viewer: s{{run}}_14
{ "text": "wow" }
HTTP 201

POST {{host2}}/posts/{{p1}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p1}}/comments
X-Viewer: s{{run}}_14
{ "text": "wow" }
HTTP 201

POST {{host2}}/posts/{{p2}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p2}}/comments
X-Viewer: s{{run}}_14
{ "text": "wow" }
HTTP 201

POST {{host2}}/posts/{{p3}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p3}}/comments
X-Viewer: s{{run}}_14
{ "text": "wow" }
HTTP 201

POST {{host2}}/posts/{{p4}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p4}}/comments
X-Viewer: s{{run}}_14
{ "text": "wow" }
HTTP 201

DELETE {{host2}}/posts/{{p3}}/likes
X-Viewer: s{{run}}_14
HTTP 200

DELETE {{host2}}/posts/{{p4}}/likes
X-Viewer: s{{run}}_14
HTTP 200

POST {{host2}}/posts/{{p5}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p6}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p7}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p8}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p9}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p10}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p11}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p12}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p13}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p14}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p15}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p16}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p17}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p18}}/likes
X-Viewer: s{{run}}_14
HTTP 201

POST {{host2}}/posts/{{p19}}/likes
X-Viewer: s{{run}}_14
HTTP 201
