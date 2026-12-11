# Likes: one group per post while it is unread, the latest actors first, undone likes leave the group.
# In-app notifications may lag up to 5 s: those requests are retried.

POST {{host}}/users
{ "username": "nl{{run}}_r", "email": "nl{{run}}_r@example.com", "password": "12345678", "display_name": "R" }
HTTP 201

POST {{host}}/users
{ "username": "nl{{run}}_a", "email": "nl{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "nl{{run}}_b", "email": "nl{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "nl{{run}}_c", "email": "nl{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

POST {{host}}/users
{ "username": "nl{{run}}_d", "email": "nl{{run}}_d@example.com", "password": "12345678", "display_name": "D" }
HTTP 201
[Captures]
d_id: jsonpath "$.id"

POST {{host}}/users/nl{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/users/nl{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/users/nl{{run}}_a/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
ap: jsonpath "$.id"

# a likes p
POST {{host}}/posts/{{p}}/likes
X-Viewer: nl{{run}}_a
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_a"
jsonpath "$.items[0].read" == false
jsonpath "$.items[0].post_id" == "{{p}}"
jsonpath "$.items[0].comment_id" == null
jsonpath "$.items[0].actors[0].display_name" == "A"
jsonpath "$.items[0].updated_at" isString

# b, c, d like p too: one group, the 3 latest actors, 4 in all
POST {{host}}/posts/{{p}}/likes
X-Viewer: nl{{run}}_b
[Options]
delay: 3
HTTP 201

POST {{host}}/posts/{{p}}/likes
X-Viewer: nl{{run}}_c
[Options]
delay: 3
HTTP 201

POST {{host}}/posts/{{p}}/likes
X-Viewer: nl{{run}}_d
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 4
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_d"
jsonpath "$.items[0].actors[1].username" == "nl{{run}}_c"
jsonpath "$.items[0].actors[2].username" == "nl{{run}}_b"

# own likes notify nobody; a's post liked by r notifies a
POST {{host}}/posts/{{p}}/likes
X-Viewer: nl{{run}}_r
[Options]
delay: 3
HTTP 201

POST {{host}}/posts/{{ap}}/likes
X-Viewer: nl{{run}}_r
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 4
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_d"
jsonpath "$.items[0].actors[1].username" == "nl{{run}}_c"
jsonpath "$.items[0].actors[2].username" == "nl{{run}}_b"

GET {{host}}/notifications
X-Viewer: nl{{run}}_a
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_r"

# another post: another group, on top
POST {{host}}/posts/{{p2}}/likes
X-Viewer: nl{{run}}_a
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_a"
jsonpath "$.items[1].type" == "like"
jsonpath "$.items[1].actor_count" == 4
jsonpath "$.items[1].actors" count == 3
jsonpath "$.items[1].actors[0].username" == "nl{{run}}_d"
jsonpath "$.items[1].actors[1].username" == "nl{{run}}_c"
jsonpath "$.items[1].actors[2].username" == "nl{{run}}_b"
jsonpath "$.items[0].post_id" == "{{p2}}"

# b unlikes: b leaves the group
DELETE {{host}}/posts/{{p}}/likes
X-Viewer: nl{{run}}_b
[Options]
delay: 3
HTTP 200

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 1
jsonpath "$.items[0].actors" count == 1
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_a"
jsonpath "$.items[1].type" == "like"
jsonpath "$.items[1].actor_count" == 3
jsonpath "$.items[1].actors" count == 3
jsonpath "$.items[1].actors[0].username" == "nl{{run}}_d"
jsonpath "$.items[1].actors[1].username" == "nl{{run}}_c"
jsonpath "$.items[1].actors[2].username" == "nl{{run}}_a"

# c unlikes and likes again: c is the latest, and p's group is on top again
DELETE {{host}}/posts/{{p}}/likes
X-Viewer: nl{{run}}_c
[Options]
delay: 3
HTTP 200

POST {{host}}/posts/{{p}}/likes
X-Viewer: nl{{run}}_c
[Options]
delay: 3
HTTP 201

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_c"
jsonpath "$.items[0].actors[1].username" == "nl{{run}}_d"
jsonpath "$.items[0].actors[2].username" == "nl{{run}}_a"
jsonpath "$.items[1].type" == "like"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nl{{run}}_a"

# a deleted actor is not shown, and comes back on restore
DELETE {{host}}/users/nl{{run}}_d
HTTP 200

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 2
jsonpath "$.items[0].actors" count == 2
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_c"
jsonpath "$.items[0].actors[1].username" == "nl{{run}}_a"
jsonpath "$.items[1].type" == "like"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nl{{run}}_a"

POST {{host}}/users/deleted/{{d_id}}/restore
HTTP 200

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_c"
jsonpath "$.items[0].actors[1].username" == "nl{{run}}_d"
jsonpath "$.items[0].actors[2].username" == "nl{{run}}_a"
jsonpath "$.items[1].type" == "like"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nl{{run}}_a"

# r blocks a: a is not shown anywhere; p2's group has nobody left and is not listed
PUT {{host}}/users/nl{{run}}_r/blocks/nl{{run}}_a
X-Viewer: nl{{run}}_r
HTTP 204

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 2
jsonpath "$.items[0].actors" count == 2
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_c"
jsonpath "$.items[0].actors[1].username" == "nl{{run}}_d"

DELETE {{host}}/users/nl{{run}}_r/blocks/nl{{run}}_a
X-Viewer: nl{{run}}_r
HTTP 204

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_c"
jsonpath "$.items[0].actors[1].username" == "nl{{run}}_d"
jsonpath "$.items[0].actors[2].username" == "nl{{run}}_a"
jsonpath "$.items[1].type" == "like"
jsonpath "$.items[1].actor_count" == 1
jsonpath "$.items[1].actors" count == 1
jsonpath "$.items[1].actors[0].username" == "nl{{run}}_a"

# pages
GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Query]
limit: 1
HTTP 200
[Captures]
nc: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Query]
limit: 1
cursor: {{nc}}
HTTP 200
[Asserts]
jsonpath "$.items[0].post_id" == "{{p2}}"
jsonpath "$.next_cursor" == null

# a deleted post takes its notifications with it
DELETE {{host}}/posts/{{p2}}
HTTP 204

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].type" == "like"
jsonpath "$.items[0].actor_count" == 3
jsonpath "$.items[0].actors" count == 3
jsonpath "$.items[0].actors[0].username" == "nl{{run}}_c"
jsonpath "$.items[0].actors[1].username" == "nl{{run}}_d"
jsonpath "$.items[0].actors[2].username" == "nl{{run}}_a"

# the viewer is required
GET {{host}}/notifications
HTTP 401

GET {{host}}/notifications/unread-count
HTTP 401

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Query]
limit: 51
HTTP 422

GET {{host}}/notifications
X-Viewer: nl{{run}}_r
[Query]
cursor: x
HTTP 422

