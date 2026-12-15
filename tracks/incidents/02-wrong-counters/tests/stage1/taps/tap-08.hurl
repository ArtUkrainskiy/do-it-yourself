# One of 16 identical sequences at the same moment: Bob likes three posts, Carl takes back his like of the other two, Bob
# deletes his five comments. Whoever comes second finds it done: no error.

GET {{host}}/users/t{{run}}_anna/posts
HTTP 200
[Captures]
p0: jsonpath "$.items[4].id"
p1: jsonpath "$.items[3].id"
p2: jsonpath "$.items[2].id"
p3: jsonpath "$.items[1].id"
p4: jsonpath "$.items[0].id"

GET {{host}}/users/t{{run}}_notes/posts
HTTP 200
[Captures]
k0: jsonpath "$.items[4].text"
k1: jsonpath "$.items[3].text"
k2: jsonpath "$.items[2].text"
k3: jsonpath "$.items[1].text"
k4: jsonpath "$.items[0].text"

POST {{host2}}/posts/{{p0}}/likes
X-Viewer: t{{run}}_bob
HTTP *
[Asserts]
status toString matches /^(200|201)$/

POST {{host2}}/posts/{{p1}}/likes
X-Viewer: t{{run}}_bob
HTTP *
[Asserts]
status toString matches /^(200|201)$/

POST {{host2}}/posts/{{p2}}/likes
X-Viewer: t{{run}}_bob
HTTP *
[Asserts]
status toString matches /^(200|201)$/

DELETE {{host2}}/posts/{{p3}}/likes
X-Viewer: t{{run}}_carl
HTTP 200

DELETE {{host2}}/posts/{{p4}}/likes
X-Viewer: t{{run}}_carl
HTTP 200

DELETE {{host2}}/comments/{{k0}}
X-Viewer: t{{run}}_bob
HTTP *
[Asserts]
status toString matches /^(204|404)$/

DELETE {{host2}}/comments/{{k1}}
X-Viewer: t{{run}}_bob
HTTP *
[Asserts]
status toString matches /^(204|404)$/

DELETE {{host2}}/comments/{{k2}}
X-Viewer: t{{run}}_bob
HTTP *
[Asserts]
status toString matches /^(204|404)$/

DELETE {{host2}}/comments/{{k3}}
X-Viewer: t{{run}}_bob
HTTP *
[Asserts]
status toString matches /^(204|404)$/

DELETE {{host2}}/comments/{{k4}}
X-Viewer: t{{run}}_bob
HTTP *
[Asserts]
status toString matches /^(204|404)$/
