# The search cluster: one document per post, within 5 seconds of every change.

PUT {{search}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "ix{{run}}_a", "email": "ix{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "ix{{run}}_b", "email": "ix{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "ix{{run}}_c", "email": "ix{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users/ix{{run}}_a/posts
[Options]
delay: 3
{ "text": "hello #ix{{run}}a", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p1: jsonpath "$.id"
p1_at: jsonpath "$.created_at"

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.deleted" == false
jsonpath "$.doc.author" == "ix{{run}}_a"
jsonpath "$.doc.text" == "hello #ix{{run}}a"
jsonpath "$.doc.hashtags" count == 1
jsonpath "$.doc.hashtags[0]" == "ix{{run}}a"
jsonpath "$.doc.like_count" == 0
jsonpath "$.doc.created_at" == "{{p1_at}}"
jsonpath "$.doc.public" == true
jsonpath "$.version" >= 1

# an imported post
POST {{host}}/users/ix{{run}}_a/posts
[Options]
delay: 3
{ "text": "from the old app", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2020-05-01T10:00:00Z" }
HTTP 201
[Captures]
p2: jsonpath "$.id"
p2_at: jsonpath "$.created_at"

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.created_at" == "{{p2_at}}"
jsonpath "$.doc.hashtags" count == 0

# an edit
PATCH {{host}}/posts/{{p1}}
{ "text": "changed #ix{{run}}b #ix{{run}}c" }
HTTP 200

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.text" == "changed #ix{{run}}b #ix{{run}}c"
jsonpath "$.doc.hashtags[0]" == "ix{{run}}b"
jsonpath "$.doc.hashtags[1]" == "ix{{run}}c"
jsonpath "$.doc.created_at" == "{{p1_at}}"

# likes and an unlike
POST {{host}}/posts/{{p1}}/likes
X-Viewer: ix{{run}}_b
HTTP 201

POST {{host}}/posts/{{p1}}/likes
X-Viewer: ix{{run}}_c
HTTP 201

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.like_count" == 2

DELETE {{host}}/posts/{{p1}}/likes
X-Viewer: ix{{run}}_c
HTTP 200

GET {{search}}/_mock/docs/{{p1}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.doc.like_count" == 1

# a deleted post: deleted in the cluster
DELETE {{host}}/posts/{{p2}}
HTTP 204

GET {{search}}/_mock/docs/{{p2}}
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.deleted" == true

GET {{search}}/_mock/docs
[Query]
author: ix{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{p1}}"

