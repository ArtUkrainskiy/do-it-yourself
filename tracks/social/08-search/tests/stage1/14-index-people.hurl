# Changes of people that change documents: a new username, privacy, a deleted author, a deleted liker.

PUT {{search}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "ip{{run}}_a", "email": "ip{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201
[Captures]
a_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "ip{{run}}_b", "email": "ip{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "ip{{run}}_c", "email": "ip{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users/ip{{run}}_a/posts
[Options]
delay: 3
{ "text": "one", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/users/ip{{run}}_a/posts
[Options]
delay: 3
{ "text": "two", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2021-01-01T00:00:00Z" }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/users/ip{{run}}_c/posts
[Options]
delay: 3
{ "text": "by c", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
c1: jsonpath "$.id"

POST {{host}}/posts/{{p1}}/likes
X-Viewer: ip{{run}}_b
HTTP 201

POST {{host}}/posts/{{p1}}/likes
X-Viewer: ip{{run}}_c
HTTP 201

POST {{host}}/posts/{{c1}}/likes
X-Viewer: ip{{run}}_b
HTTP 201

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.like_count" == 2

GET {{search}}/_mock/docs/{{c1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.like_count" == 1

# a renames: both documents
PATCH {{host}}/users/ip{{run}}_a
{ "username": "ip{{run}}_ax" }
HTTP 200

GET {{search}}/_mock/docs
[Options]
retry: 25
retry-interval: 200
[Query]
author: ip{{run}}_ax
HTTP 200
[Asserts]
jsonpath "$.items" count == 2

GET {{search}}/_mock/docs
[Query]
author: ip{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.author" == "ip{{run}}_ax"

# a goes private, and public again
PATCH {{host}}/users/ip{{run}}_ax
{ "is_private": true }
HTTP 200

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.public" == false

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.public" == false

PATCH {{host}}/users/ip{{run}}_ax
{ "is_private": false }
HTTP 200

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.public" == true

# a is deleted: the documents are deleted; restored: written again
DELETE {{host}}/users/ip{{run}}_ax
HTTP 200

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.deleted" == true

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.deleted" == true

POST {{host}}/users/deleted/{{a_id}}/restore
HTTP 200

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.deleted" == false
jsonpath "$.doc.author" == "ip{{run}}_ax"
jsonpath "$.doc.like_count" == 2

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.deleted" == false

# b (a liker) is deleted: like_count drops on everything b liked; restored: back
DELETE {{host}}/users/ip{{run}}_b
HTTP 200

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.like_count" == 1

GET {{search}}/_mock/docs/{{c1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.like_count" == 0

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.like_count" == 2

GET {{search}}/_mock/docs/{{c1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.like_count" == 1

