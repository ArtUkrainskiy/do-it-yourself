# The gateway fails: every push still arrives, exactly once, and the API does not wait for it.

PUT {{push}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "ng{{run}}_r", "email": "ng{{run}}_r@example.com", "password": "12345678", "display_name": "R" }
HTTP 201
[Captures]
r_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "ng{{run}}_a", "email": "ng{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "ng{{run}}_b", "email": "ng{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "ng{{run}}_c", "email": "ng{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "ng{{run}}_d", "email": "ng{{run}}_d@example.com", "password": "12345678", "display_name": "D" }
HTTP 201

POST {{host}}/users/ng{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/users/ng{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/users/ng{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p3: jsonpath "$.id"

# the first two attempts of every push fail, nothing delivered: retry
PUT {{push}}/_mock/mode
{ "fail_first": 2, "fail": "before" }
HTTP 200

POST {{host}}/posts/{{p1}}/likes
X-Viewer: ng{{run}}_a
[Options]
delay: 3
HTTP 201

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
jsonpath "$.delivered[*].text" includes "ng{{run}}_a liked your post"
jsonpath "$.attempts" >= 3

# the first two attempts are delivered but answered 500: retry with the same key, or it arrives three times
PUT {{push}}/_mock/mode
{ "fail_first": 2, "fail": "after" }
HTTP 200

POST {{host}}/posts/{{p2}}/likes
X-Viewer: ng{{run}}_b
[Options]
delay: 3
HTTP 201

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.attempts" >= 6

GET {{push}}/_mock/pushes
[Options]
delay: 1000
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 2
jsonpath "$.delivered[*].text" includes "ng{{run}}_a liked your post"
jsonpath "$.delivered[*].text" includes "ng{{run}}_b liked your post"

# a slow gateway (3 s): the like answers at once, the push arrives later
PUT {{push}}/_mock/mode
{ "delay_ms": 3000 }
HTTP 200

POST {{host}}/posts/{{p3}}/likes
X-Viewer: ng{{run}}_c
HTTP 201
[Asserts]
duration < 1000

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 3
jsonpath "$.delivered[*].text" includes "ng{{run}}_a liked your post"
jsonpath "$.delivered[*].text" includes "ng{{run}}_b liked your post"
jsonpath "$.delivered[*].text" includes "ng{{run}}_c liked your post"

# the gateway is down for 5 s: the push waits, and arrives after it is back
PUT {{push}}/_mock/mode
{ "down": true }
HTTP 200

POST {{host}}/users/ng{{run}}_r/followers
X-Viewer: ng{{run}}_d
[Options]
delay: 3
HTTP 201

PUT {{push}}/_mock/mode
[Options]
delay: 5000
{}
HTTP 200

GET {{push}}/_mock/pushes
[Options]
retry: 50
retry-interval: 200
[Query]
user_id: {{r_id}}
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 4
jsonpath "$.delivered[*].text" includes "ng{{run}}_a liked your post"
jsonpath "$.delivered[*].text" includes "ng{{run}}_b liked your post"
jsonpath "$.delivered[*].text" includes "ng{{run}}_c liked your post"
jsonpath "$.delivered[*].text" includes "ng{{run}}_d started following you"
jsonpath "$.rejected" == 0

