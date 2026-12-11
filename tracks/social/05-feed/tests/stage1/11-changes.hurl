# Changes elsewhere reach the feed within 5 s; the content of every post is always current.

POST {{host}}/users
{ "username": "ch{{run}}_v", "email": "ch{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "ch{{run}}_a", "email": "ch{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201
[Captures]
a_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "ch{{run}}_b", "email": "ch{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "ch{{run}}_c", "email": "ch{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users/ch{{run}}_a/followers
X-Viewer: ch{{run}}_v
HTTP 201

POST {{host}}/users/ch{{run}}_b/followers
X-Viewer: ch{{run}}_v
HTTP 201

POST {{host}}/users/ch{{run}}_c/followers
X-Viewer: ch{{run}}_v
HTTP 201

POST {{host}}/users/ch{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a1: jsonpath "$.id"

POST {{host}}/users/ch{{run}}_b/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
b1: jsonpath "$.id"

POST {{host}}/users/ch{{run}}_c/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
c1: jsonpath "$.id"

POST {{host}}/users/ch{{run}}_a/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
a2: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].id" == "{{a2}}"
jsonpath "$.items[1].id" == "{{c1}}"
jsonpath "$.items[2].id" == "{{b1}}"
jsonpath "$.items[3].id" == "{{a1}}"

# the content is always current, with no lag: an edit, a like, a new username
PATCH {{host}}/posts/{{a1}}
{ "text": "edited #fresh" }
HTTP 200

POST {{host}}/posts/{{a1}}/likes
X-Viewer: ch{{run}}_v
HTTP 201

PATCH {{host}}/users/ch{{run}}_a
{ "username": "ch{{run}}_ax", "display_name": "Renamed" }
HTTP 200

GET {{host}}/feed
X-Viewer: ch{{run}}_v
HTTP 200
[Asserts]
jsonpath "$.items[3].id" == "{{a1}}"
jsonpath "$.items[3].text" == "edited #fresh"
jsonpath "$.items[3].hashtags[0]" == "fresh"
jsonpath "$.items[3].like_count" == 1
jsonpath "$.items[3].liked_by_me" == true
jsonpath "$.items[3].author.username" == "ch{{run}}_ax"
jsonpath "$.items[3].author.display_name" == "Renamed"

PATCH {{host}}/users/ch{{run}}_ax
{ "username": "ch{{run}}_a" }
HTTP 200

# unfollow: b's posts go; follow again: they come back
DELETE {{host}}/users/ch{{run}}_b/followers/ch{{run}}_v
X-Viewer: ch{{run}}_v
HTTP 204

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{a2}}"
jsonpath "$.items[1].id" == "{{c1}}"
jsonpath "$.items[2].id" == "{{a1}}"

POST {{host}}/users/ch{{run}}_b/followers
X-Viewer: ch{{run}}_v
HTTP 201

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].id" == "{{a2}}"
jsonpath "$.items[1].id" == "{{c1}}"
jsonpath "$.items[2].id" == "{{b1}}"
jsonpath "$.items[3].id" == "{{a1}}"

# a post is deleted
DELETE {{host}}/posts/{{a2}}
HTTP 204

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{c1}}"
jsonpath "$.items[1].id" == "{{b1}}"
jsonpath "$.items[2].id" == "{{a1}}"

# the author is deleted, then restored
DELETE {{host}}/users/ch{{run}}_a
HTTP 200

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{c1}}"
jsonpath "$.items[1].id" == "{{b1}}"

POST {{host}}/users/deleted/{{a_id}}/restore
HTTP 200

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{c1}}"
jsonpath "$.items[1].id" == "{{b1}}"
jsonpath "$.items[2].id" == "{{a1}}"

# the author removes v from followers
DELETE {{host}}/users/ch{{run}}_c/followers/ch{{run}}_v
X-Viewer: ch{{run}}_c
HTTP 204

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{a1}}"

# blocks cut the follows both ways (lab 03): b blocks v, v blocks a
PUT {{host}}/users/ch{{run}}_b/blocks/ch{{run}}_v
X-Viewer: ch{{run}}_b
HTTP 204

PUT {{host}}/users/ch{{run}}_v/blocks/ch{{run}}_a
X-Viewer: ch{{run}}_v
HTTP 204

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# a new post by someone v follows arrives
POST {{host}}/users/ch{{run}}_c/followers
X-Viewer: ch{{run}}_v
HTTP 201

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{c1}}"

POST {{host}}/users/ch{{run}}_c/posts
[Options]
delay: 3
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
c2: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: ch{{run}}_v
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{c2}}"
jsonpath "$.items[1].id" == "{{c1}}"

