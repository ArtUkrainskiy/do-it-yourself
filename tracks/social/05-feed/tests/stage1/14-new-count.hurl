# "N new posts": the posts in the feed newer than the top one the app has shown.

POST {{host}}/users
{ "username": "nc{{run}}_v", "email": "nc{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "nc{{run}}_a", "email": "nc{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "nc{{run}}_b", "email": "nc{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users/nc{{run}}_a/followers
X-Viewer: nc{{run}}_v
HTTP 201

POST {{host}}/users/nc{{run}}_b/followers
X-Viewer: nc{{run}}_v
HTTP 201

POST {{host}}/users/nc{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a1: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: nc{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Captures]
top: jsonpath "$.items[0].created_at"
[Asserts]
jsonpath "$.items[0].id" == "{{a1}}"

GET {{host}}/feed/new-count
X-Viewer: nc{{run}}_v
[Query]
since: {{top}}
HTTP 200
[Asserts]
jsonpath "$.count" == 0

POST {{host}}/users/nc{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a2: jsonpath "$.id"

POST {{host}}/users/nc{{run}}_b/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
b1: jsonpath "$.id"

POST {{host}}/users/nc{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a3: jsonpath "$.id"

GET {{host}}/feed/new-count
X-Viewer: nc{{run}}_v
[Options]
retry: 25
retry-interval: 200
[Query]
since: {{top}}
HTTP 200
[Asserts]
jsonpath "$.count" == 3

# an imported old post is in the feed, but not newer than the top
POST {{host}}/users/nc{{run}}_b/posts
[Options]
delay: 3
{ "text": "old", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "{{ago_7d}}" }
HTTP 201
[Captures]
old: jsonpath "$.id"

# wait until it has arrived: before that the count is right for the wrong reason
GET {{host}}/feed
X-Viewer: nc{{run}}_v
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 50
HTTP 200
[Asserts]
jsonpath "$.items[*].id" contains "{{old}}"

GET {{host}}/feed/new-count
X-Viewer: nc{{run}}_v
[Options]
retry: 25
retry-interval: 200
[Query]
since: {{top}}
HTTP 200
[Asserts]
jsonpath "$.count" == 3

# own post
POST {{host}}/users/nc{{run}}_v/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
v1: jsonpath "$.id"

GET {{host}}/feed/new-count
X-Viewer: nc{{run}}_v
[Options]
retry: 25
retry-interval: 200
[Query]
since: {{top}}
HTTP 200
[Asserts]
jsonpath "$.count" == 4

# b is unfollowed: b's post does not count any more
DELETE {{host}}/users/nc{{run}}_b/followers/nc{{run}}_v
X-Viewer: nc{{run}}_v
HTTP 204

GET {{host}}/feed/new-count
X-Viewer: nc{{run}}_v
[Options]
retry: 25
retry-interval: 200
[Query]
since: {{top}}
HTTP 200
[Asserts]
jsonpath "$.count" == 3

# an old moment counts the whole window
GET {{host}}/feed/new-count
X-Viewer: nc{{run}}_v
[Options]
retry: 25
retry-interval: 200
[Query]
since: {{ago_31d}}
HTTP 200
[Asserts]
jsonpath "$.count" == 4

GET {{host}}/feed/new-count
X-Viewer: nc{{run}}_v
HTTP 422

GET {{host}}/feed/new-count
X-Viewer: nc{{run}}_v
[Query]
since: yesterday
HTTP 422

GET {{host}}/feed/new-count
[Query]
since: {{top}}
HTTP 401

