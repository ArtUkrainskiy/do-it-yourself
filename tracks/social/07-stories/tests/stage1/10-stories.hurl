# Stories: create, validation, who sees what (lab 03 visibility + the close friends audience), delete.

POST {{host}}/users
{ "username": "st{{run}}_a", "email": "st{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201
[Captures]
a_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "st{{run}}_b", "email": "st{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "st{{run}}_c", "email": "st{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "st{{run}}_pv", "email": "st{{run}}_pv@example.com", "password": "12345678", "display_name": "PV" }
HTTP 201

PATCH {{host}}/users/st{{run}}_pv
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "st{{run}}_f", "email": "st{{run}}_f@example.com", "password": "12345678", "display_name": "F" }
HTTP 201

POST {{host}}/users
{ "username": "st{{run}}_x", "email": "st{{run}}_x@example.com", "password": "12345678", "display_name": "X" }
HTTP 201

POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
s1: jsonpath "$.id"
[Asserts]
jsonpath "$.audience" == "everyone"
jsonpath "$.author.username" == "st{{run}}_a"
jsonpath "$.media.kind" == "photo"
jsonpath "$.published_at" isString
jsonpath "$.expires_at" isString
jsonpath "$.seen" == false
jsonpath "$.view_count" == null

POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "video", "url": "https://cdn.example.com/v.mp4", "width": 720, "height": 1280, "duration_ms": 60000} }
HTTP 201
[Captures]
s2: jsonpath "$.id"

# validation
POST {{host}}/users/st{{run}}_a/stories
{ }
HTTP 422
[Asserts]
jsonpath "$.error.fields.media" exists

POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}] }
HTTP 422

POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "video", "url": "https://cdn.example.com/v.mp4", "width": 720, "height": 1280, "duration_ms": 60001} }
HTTP 422

POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "audience": "friends" }
HTTP 422

POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "published_at": "{{in_8d}}" }
HTTP 422

POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "published_at": "2009-12-31T23:59:59Z" }
HTTP 422

POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "published_at": "tomorrow" }
HTTP 422

POST {{host}}/users/nobody_{{run}}/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 404

# everyone sees them, oldest first
GET {{host}}/users/st{{run}}_a/stories
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s1}}"
jsonpath "$.items[1].id" == "{{s2}}"

GET {{host}}/users/st{{run}}_a/stories
X-Viewer: st{{run}}_c
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s1}}"
jsonpath "$.items[1].id" == "{{s2}}"

# a close friends story: only for the close friends and the author
POST {{host}}/users/st{{run}}_a/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920}, "audience": "close_friends" }
HTTP 201
[Captures]
s3: jsonpath "$.id"

GET {{host}}/users/st{{run}}_a/stories
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s1}}"
jsonpath "$.items[1].id" == "{{s2}}"

GET {{host}}/users/st{{run}}_a/stories
X-Viewer: st{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{s1}}"
jsonpath "$.items[1].id" == "{{s2}}"
jsonpath "$.items[2].id" == "{{s3}}"

GET {{host}}/stories/{{s3}}
X-Viewer: st{{run}}_b
HTTP 404

PUT {{host}}/users/st{{run}}_a/close-friends/st{{run}}_b
X-Viewer: st{{run}}_a
[Options]
delay: 3
HTTP 204

GET {{host}}/users/st{{run}}_a/stories
X-Viewer: st{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{s1}}"
jsonpath "$.items[1].id" == "{{s2}}"
jsonpath "$.items[2].id" == "{{s3}}"

GET {{host}}/stories/{{s3}}
X-Viewer: st{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.audience" == "close_friends"

GET {{host}}/users/st{{run}}_a/stories
X-Viewer: st{{run}}_c
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s1}}"
jsonpath "$.items[1].id" == "{{s2}}"

GET {{host}}/stories/{{s3}}
X-Viewer: st{{run}}_c
HTTP 404

# the list counts now: b is removed
DELETE {{host}}/users/st{{run}}_a/close-friends/st{{run}}_b
X-Viewer: st{{run}}_a
HTTP 204

GET {{host}}/stories/{{s3}}
X-Viewer: st{{run}}_b
HTTP 404

# a private account: 403 for strangers, visible to followers
POST {{host}}/users/st{{run}}_pv/stories
[Options]
delay: 3
{ "media": {"kind": "photo", "url": "https://cdn.example.com/s.jpg", "width": 1080, "height": 1920} }
HTTP 201
[Captures]
p1: jsonpath "$.id"

GET {{host}}/users/st{{run}}_pv/stories
X-Viewer: st{{run}}_c
HTTP 403
[Asserts]
jsonpath "$.error.code" == "private"

GET {{host}}/stories/{{p1}}
X-Viewer: st{{run}}_c
HTTP 404

POST {{host}}/users/st{{run}}_pv/followers
X-Viewer: st{{run}}_f
HTTP 202

POST {{host}}/users/st{{run}}_pv/follow-requests/st{{run}}_f/approve
X-Viewer: st{{run}}_pv
HTTP 200

GET {{host}}/users/st{{run}}_pv/stories
X-Viewer: st{{run}}_f
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{p1}}"

# a close friend of a private account still needs to follow it
PUT {{host}}/users/st{{run}}_pv/close-friends/st{{run}}_x
X-Viewer: st{{run}}_pv
[Options]
delay: 3
HTTP 204

GET {{host}}/stories/{{p1}}
X-Viewer: st{{run}}_x
HTTP 404

# a blocks c: for c, a does not exist
PUT {{host}}/users/st{{run}}_a/blocks/st{{run}}_c
X-Viewer: st{{run}}_a
HTTP 204

GET {{host}}/users/st{{run}}_a/stories
X-Viewer: st{{run}}_c
HTTP 404

GET {{host}}/stories/{{s1}}
X-Viewer: st{{run}}_c
HTTP 404

# view_count: the author only
GET {{host}}/stories/{{s1}}
X-Viewer: st{{run}}_a
HTTP 200
[Asserts]
jsonpath "$.view_count" == 0

GET {{host}}/stories/{{s1}}
X-Viewer: st{{run}}_b
HTTP 200
[Asserts]
jsonpath "$.view_count" == null
jsonpath "$.seen" == false

# delete: the author only
DELETE {{host}}/stories/{{s1}}
X-Viewer: st{{run}}_b
HTTP 403

DELETE {{host}}/stories/{{s1}}
X-Viewer: st{{run}}_c
HTTP 404

DELETE {{host}}/stories/{{s1}}
HTTP 401

DELETE {{host}}/stories/{{s2}}
X-Viewer: st{{run}}_a
HTTP 204

DELETE {{host}}/stories/{{s2}}
X-Viewer: st{{run}}_a
HTTP 404

GET {{host}}/users/st{{run}}_a/stories
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{s1}}"

# a deleted author's stories are gone, and come back
DELETE {{host}}/users/st{{run}}_a
HTTP 200

GET {{host}}/stories/{{s1}}
HTTP 404

POST {{host}}/users/deleted/{{a_id}}/restore
HTTP 200

GET {{host}}/users/st{{run}}_a/stories
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{s1}}"

GET {{host}}/stories/not-an-id
HTTP 404

GET {{host}}/stories/00000000-0000-0000-0000-000000000000
HTTP 404

