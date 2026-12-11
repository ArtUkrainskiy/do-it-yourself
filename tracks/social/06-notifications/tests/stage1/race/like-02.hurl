# nx{{run}}_u02 likes r's post at the same time as everyone else
GET {{host}}/users/nx{{run}}_r/posts
HTTP 200
[Captures]
p: jsonpath "$.items[0].id"

POST {{host}}/posts/{{p}}/likes
X-Viewer: nx{{run}}_u02
HTTP 201

