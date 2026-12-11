# Reading: the badge, read up to a moment, new events after reading start a new group.

POST {{host}}/users
{ "username": "nr{{run}}_r", "email": "nr{{run}}_r@example.com", "password": "12345678", "display_name": "R" }
HTTP 201

POST {{host}}/users
{ "username": "nr{{run}}_a", "email": "nr{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "nr{{run}}_b", "email": "nr{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "nr{{run}}_c", "email": "nr{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users/nr{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/users/nr{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/posts/{{p}}/likes
X-Viewer: nr{{run}}_a
[Options]
delay: 3
HTTP 201

POST {{host}}/posts/{{p}}/likes
X-Viewer: nr{{run}}_b
[Options]
delay: 3
HTTP 201

POST {{host}}/posts/{{p2}}/likes
X-Viewer: nr{{run}}_a
[Options]
delay: 3
HTTP 201

POST {{host}}/users/nr{{run}}_r/followers
X-Viewer: nr{{run}}_c
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications/unread-count
X-Viewer: nr{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.count" == 3

GET {{host}}/notifications
X-Viewer: nr{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].type" == "follow"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nr{{run}}_c"
jsonpath "$.items[0].read" == false
jsonpath "$.items[1].type" == "like"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nr{{run}}_a"
jsonpath "$.items[1].read" == false
jsonpath "$.items[2].type" == "like"
jsonpath "$.items[2].actor_count" == 2
jsonpath "$.items[2].actors" count == 2
jsonpath "$.items[2].actors[0].username" == "nr{{run}}_b"
jsonpath "$.items[2].actors[1].username" == "nr{{run}}_a"
jsonpath "$.items[2].read" == false

GET {{host}}/notifications
X-Viewer: nr{{run}}_r
HTTP 200
[Captures]
t_top: jsonpath "$.items[0].updated_at"
t_mid: jsonpath "$.items[1].updated_at"

# read up to the middle one (inclusive, to the millisecond): the newest stays unread
POST {{host}}/notifications/read
X-Viewer: nr{{run}}_r
{ "up_to": "{{t_mid}}" }
HTTP 200
[Asserts]
jsonpath "$.count" == 1

GET {{host}}/notifications/unread-count
X-Viewer: nr{{run}}_r
HTTP 200
[Asserts]
jsonpath "$.count" == 1

GET {{host}}/notifications
X-Viewer: nr{{run}}_r
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].type" == "follow"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nr{{run}}_c"
jsonpath "$.items[0].read" == false
jsonpath "$.items[1].type" == "like"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nr{{run}}_a"
jsonpath "$.items[1].read" == true
jsonpath "$.items[2].type" == "like"
jsonpath "$.items[2].actor_count" == 2
jsonpath "$.items[2].actors" count == 2
jsonpath "$.items[2].actors[0].username" == "nr{{run}}_b"
jsonpath "$.items[2].actors[1].username" == "nr{{run}}_a"
jsonpath "$.items[2].read" == true

POST {{host}}/notifications/read
X-Viewer: nr{{run}}_r
{ "up_to": "{{t_top}}" }
HTTP 200
[Asserts]
jsonpath "$.count" == 0

# a new like on p after reading: a new unread group; the read one does not change
POST {{host}}/posts/{{p}}/likes
X-Viewer: nr{{run}}_c
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications
X-Viewer: nr{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nr{{run}}_c"
jsonpath "$.items[0].read" == false
jsonpath "$.items[1].type" == "follow"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nr{{run}}_c"
jsonpath "$.items[1].read" == true
jsonpath "$.items[2].type" == "like"
jsonpath "$.items[2].actor_count" == 1
jsonpath "$.items[2].actors" count == 1
jsonpath "$.items[2].actors[0].username" == "nr{{run}}_a"
jsonpath "$.items[2].read" == true
jsonpath "$.items[3].type" == "like"
jsonpath "$.items[3].actor_count" == 2
jsonpath "$.items[3].actors" count == 2
jsonpath "$.items[3].actors[0].username" == "nr{{run}}_b"
jsonpath "$.items[3].actors[1].username" == "nr{{run}}_a"
jsonpath "$.items[3].read" == true

GET {{host}}/notifications/unread-count
X-Viewer: nr{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.count" == 1

# undoing still removes from a read group
DELETE {{host}}/posts/{{p}}/likes
X-Viewer: nr{{run}}_b
[Options]
delay: 3
HTTP 200

GET {{host}}/notifications
X-Viewer: nr{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nr{{run}}_c"
jsonpath "$.items[0].read" == false
jsonpath "$.items[1].type" == "follow"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nr{{run}}_c"
jsonpath "$.items[1].read" == true
jsonpath "$.items[2].type" == "like"
jsonpath "$.items[2].actor_count" == 1
jsonpath "$.items[2].actors" count == 1
jsonpath "$.items[2].actors[0].username" == "nr{{run}}_a"
jsonpath "$.items[2].read" == true
jsonpath "$.items[3].type" == "like"
jsonpath "$.items[3].actor_count" == 1
jsonpath "$.items[3].actors" count == 1
jsonpath "$.items[3].actors[0].username" == "nr{{run}}_a"
jsonpath "$.items[3].read" == true

# more likes join the unread group, not the read one
POST {{host}}/posts/{{p}}/likes
X-Viewer: nr{{run}}_b
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications
X-Viewer: nr{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 2
jsonpath "$.items[0].actors" count == 2
jsonpath "$.items[0].actors[0].username" == "nr{{run}}_b"
jsonpath "$.items[0].actors[1].username" == "nr{{run}}_c"
jsonpath "$.items[0].read" == false
jsonpath "$.items[1].type" == "follow"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nr{{run}}_c"
jsonpath "$.items[1].read" == true
jsonpath "$.items[2].type" == "like"
jsonpath "$.items[2].actor_count" == 1
jsonpath "$.items[2].actors" count == 1
jsonpath "$.items[2].actors[0].username" == "nr{{run}}_a"
jsonpath "$.items[2].read" == true
jsonpath "$.items[3].type" == "like"
jsonpath "$.items[3].actor_count" == 1
jsonpath "$.items[3].actors" count == 1
jsonpath "$.items[3].actors[0].username" == "nr{{run}}_a"
jsonpath "$.items[3].read" == true

# up_to in the past marks nothing
POST {{host}}/notifications/read
X-Viewer: nr{{run}}_r
{ "up_to": "{{ago_1d}}" }
HTTP 200
[Asserts]
jsonpath "$.count" == 1

POST {{host}}/notifications/read
X-Viewer: nr{{run}}_r
{ }
HTTP 422

POST {{host}}/notifications/read
X-Viewer: nr{{run}}_r
{ "up_to": "soon" }
HTTP 422

POST {{host}}/notifications/read
{ "up_to": "{{t_top}}" }
HTTP 401

