# What release 1.14 has brought, and the feed as it was before.

POST {{host}}/users
{"username": "ann_{{run}}", "display_name": "Somebody"}
HTTP 201

POST {{host}}/users
{"username": "bob_{{run}}", "display_name": "Somebody"}
HTTP 201

POST {{host}}/users
{"username": "cat_{{run}}", "display_name": "Somebody"}
HTTP 201

POST {{host}}/users
{"username": "me_{{run}}", "display_name": "Somebody"}
HTTP 201

# nobody is followed, nothing is written: an empty feed
GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0
jsonpath "$.next_cursor" == null

POST {{host}}/posts
X-Viewer: ann_{{run}}
{"text": "a1"}
HTTP 201
[Captures]
a1: jsonpath "$.id"
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.liked_by_me" == false
jsonpath "$.author.username" == "ann_{{run}}"

POST {{host}}/posts
X-Viewer: bob_{{run}}
{"text": "b1"}
HTTP 201
[Captures]
b1: jsonpath "$.id"
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.liked_by_me" == false
jsonpath "$.author.username" == "bob_{{run}}"

POST {{host}}/posts
X-Viewer: cat_{{run}}
{"text": "c1"}
HTTP 201
[Captures]
c1: jsonpath "$.id"
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.liked_by_me" == false
jsonpath "$.author.username" == "cat_{{run}}"

PUT {{host}}/users/ann_{{run}}/follow
X-Viewer: me_{{run}}
HTTP 204

PUT {{host}}/users/bob_{{run}}/follow
X-Viewer: me_{{run}}
HTTP 204

PUT {{host}}/users/bob_{{run}}/follow
X-Viewer: me_{{run}}
HTTP 204

# the old posts of the people you follow are there at once; a stranger is not
GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].text" == "b1"
jsonpath "$.items[1].text" == "a1"

POST {{host}}/posts
X-Viewer: me_{{run}}
{"text": "m1"}
HTTP 201
[Captures]
m1: jsonpath "$.id"
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.liked_by_me" == false
jsonpath "$.author.username" == "me_{{run}}"

# your own posts are in your feed
GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].text" == "m1"
jsonpath "$.items[1].text" == "b1"
jsonpath "$.items[2].text" == "a1"

POST {{host}}/posts
X-Viewer: ann_{{run}}
{"text": "a2"}
HTTP 201
[Captures]
a2: jsonpath "$.id"
[Asserts]
jsonpath "$.like_count" == 0
jsonpath "$.liked_by_me" == false
jsonpath "$.author.username" == "ann_{{run}}"

GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].text" == "a2"
jsonpath "$.items[1].text" == "m1"
jsonpath "$.items[2].text" == "b1"
jsonpath "$.items[3].text" == "a1"

# likes: the number and your own one, at once
POST {{host}}/posts/{{b1}}/likes
X-Viewer: me_{{run}}
HTTP 201

POST {{host}}/posts/{{b1}}/likes
X-Viewer: me_{{run}}
HTTP 200

POST {{host}}/posts/{{b1}}/likes
X-Viewer: cat_{{run}}
HTTP 201

POST {{host}}/posts/{{a1}}/likes
X-Viewer: cat_{{run}}
HTTP 201

GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].text" == "a2"
jsonpath "$.items[1].text" == "m1"
jsonpath "$.items[2].text" == "b1"
jsonpath "$.items[3].text" == "a1"
jsonpath "$.items[2].like_count" == 2
jsonpath "$.items[2].liked_by_me" == true
jsonpath "$.items[3].like_count" == 1
jsonpath "$.items[3].liked_by_me" == false
jsonpath "$.items[0].like_count" == 0

DELETE {{host}}/posts/{{b1}}/likes
X-Viewer: me_{{run}}
HTTP 204

GET {{host}}/posts/{{b1}}
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.like_count" == 1
jsonpath "$.liked_by_me" == false

# pages
GET {{host}}/feed?limit=2
X-Viewer: me_{{run}}
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].text" == "a2"
jsonpath "$.items[1].text" == "m1"

GET {{host}}/feed?limit=2&cursor={{next}}
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].text" == "b1"
jsonpath "$.items[1].text" == "a1"
jsonpath "$.next_cursor" == null

# a muted author disappears, and comes back
PUT {{host}}/users/ann_{{run}}/mute
X-Viewer: me_{{run}}
HTTP 204

GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].text" == "m1"
jsonpath "$.items[1].text" == "b1"

GET {{host}}/feed?limit=1
X-Viewer: me_{{run}}
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].text" == "m1"

GET {{host}}/feed?limit=1&cursor={{next}}
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].text" == "b1"
jsonpath "$.next_cursor" == null

DELETE {{host}}/users/ann_{{run}}/mute
X-Viewer: me_{{run}}
HTTP 204

GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].text" == "a2"
jsonpath "$.items[1].text" == "m1"
jsonpath "$.items[2].text" == "b1"
jsonpath "$.items[3].text" == "a1"

# you stop following
DELETE {{host}}/users/bob_{{run}}/follow
X-Viewer: me_{{run}}
HTTP 204

GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].text" == "a2"
jsonpath "$.items[1].text" == "m1"
jsonpath "$.items[2].text" == "a1"

# upper and lower case are the same
GET {{host}}/users/USER_4
HTTP 200
[Asserts]
jsonpath "$.username" == "user_4"

GET {{host}}/users/user_10
HTTP 200
[Asserts]
jsonpath "$.username" == "User_10"

GET {{host}}/users/ANN_{{run}}
HTTP 200
[Asserts]
jsonpath "$.username" == "ann_{{run}}"
jsonpath "$.posts_count" == 2

GET {{host}}/feed
X-Viewer: ME_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

POST {{host}}/users
{"username": "Ann_{{run}}", "display_name": "Another"}
HTTP 409

PUT {{host}}/users/BOB_{{run}}/follow
X-Viewer: me_{{run}}
HTTP 204

GET {{host}}/feed
X-Viewer: me_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].text" == "a2"
jsonpath "$.items[1].text" == "m1"
jsonpath "$.items[2].text" == "b1"
jsonpath "$.items[3].text" == "a1"

# errors
GET {{host}}/feed
HTTP 401

GET {{host}}/feed
X-Viewer: nobody_here
HTTP 401

GET {{host}}/feed?limit=0
X-Viewer: me_{{run}}
HTTP 422

GET {{host}}/feed?cursor=rubbish
X-Viewer: me_{{run}}
HTTP 422

GET {{host}}/users/nobody_here
HTTP 404

PUT {{host}}/users/me_{{run}}/mute
X-Viewer: me_{{run}}
HTTP 422
