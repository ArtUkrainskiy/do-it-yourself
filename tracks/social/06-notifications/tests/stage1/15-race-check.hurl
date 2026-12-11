# After the race: one group with everyone, and one push.

GET {{host}}/users/nx{{run}}_r
HTTP 200
[Captures]
r_id: jsonpath "$.id"

GET {{host}}/notifications
X-Viewer: nx{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].actor_count" == 20

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1

GET {{push}}/_mock/pushes
[Options]
delay: 2000
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1

