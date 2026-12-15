# An author with 20 posts, and 20 people.

POST {{host}}/users
{ "username": "s{{run}}_anna", "display_name": "anna" }
HTTP 201

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p0: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p3: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p4: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p5: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p6: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p7: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p8: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p9: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p10: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p11: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p12: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p13: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p14: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p15: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p16: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p17: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p18: jsonpath "$.id"

POST {{host}}/posts
X-Viewer: s{{run}}_anna
{ "text": "a post" }
HTTP 201
[Captures]
p19: jsonpath "$.id"

POST {{host}}/users
{ "username": "s{{run}}_1", "display_name": "1" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_2", "display_name": "2" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_3", "display_name": "3" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_4", "display_name": "4" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_5", "display_name": "5" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_6", "display_name": "6" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_7", "display_name": "7" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_8", "display_name": "8" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_9", "display_name": "9" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_10", "display_name": "10" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_11", "display_name": "11" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_12", "display_name": "12" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_13", "display_name": "13" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_14", "display_name": "14" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_15", "display_name": "15" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_16", "display_name": "16" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_17", "display_name": "17" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_18", "display_name": "18" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_19", "display_name": "19" }
HTTP 201

POST {{host}}/users
{ "username": "s{{run}}_20", "display_name": "20" }
HTTP 201
