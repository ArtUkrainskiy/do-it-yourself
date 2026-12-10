# Related hashtags: how many visible posts share each other tag with this one (co-occurrence).

POST {{host}}/users
{ "username": "r{{run}}_a", "email": "r{{run}}_a@example.com", "password": "12345678", "display_name": "U" }
HTTP 201

POST {{host}}/users
{ "username": "r{{run}}_b", "email": "r{{run}}_b@example.com", "password": "12345678", "display_name": "U" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

# rm+ra+rb, rm+ra, rm+rc (by b); a post with ra+rb+rd but without rm does not count for rm
POST {{host}}/users/r{{run}}_a/posts
{ "text": "#rm{{run}} #ra{{run}} #rb{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201

POST {{host}}/users/r{{run}}_a/posts
{ "text": "#rm{{run}} #ra{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/users/r{{run}}_b/posts
{ "text": "#rm{{run}} #rc{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201

POST {{host}}/users/r{{run}}_a/posts
{ "text": "#ra{{run}} #rb{{run}} #rd{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201

# by shared posts desc, then tag asc; the tag itself is not in the list; the path is case-insensitive
GET {{host}}/hashtags/Rm{{run}}/related
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].tag" == "ra{{run}}"
jsonpath "$.items[1].tag" == "rb{{run}}"
jsonpath "$.items[2].tag" == "rc{{run}}"
jsonpath "$.items[0].posts" == 2
jsonpath "$.items[1].posts" == 1
jsonpath "$.items[2].posts" == 1

GET {{host}}/hashtags/rm{{run}}/related?limit=1
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].tag" == "ra{{run}}"
jsonpath "$.items[0].posts" == 2

# the other direction is a different question: ra appears with rb twice, with rm twice, with rd once
GET {{host}}/hashtags/ra{{run}}/related
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].tag" == "rb{{run}}"
jsonpath "$.items[1].tag" == "rm{{run}}"
jsonpath "$.items[2].tag" == "rd{{run}}"
jsonpath "$.items[0].posts" == 2
jsonpath "$.items[1].posts" == 2
jsonpath "$.items[2].posts" == 1

# a hidden author's posts do not count, and count again after restore
DELETE {{host}}/users/r{{run}}_b
HTTP 200

GET {{host}}/hashtags/rm{{run}}/related
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].tag" == "ra{{run}}"
jsonpath "$.items[1].tag" == "rb{{run}}"
jsonpath "$.items[0].posts" == 2
jsonpath "$.items[1].posts" == 1

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

GET {{host}}/hashtags/rm{{run}}/related
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].tag" == "ra{{run}}"
jsonpath "$.items[1].tag" == "rb{{run}}"
jsonpath "$.items[2].tag" == "rc{{run}}"
jsonpath "$.items[0].posts" == 2
jsonpath "$.items[1].posts" == 1
jsonpath "$.items[2].posts" == 1

# a deleted post takes its pairs with it
DELETE {{host}}/posts/{{p2}}
HTTP 204

GET {{host}}/hashtags/rm{{run}}/related
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].tag" == "ra{{run}}"
jsonpath "$.items[1].tag" == "rb{{run}}"
jsonpath "$.items[2].tag" == "rc{{run}}"
jsonpath "$.items[0].posts" == 1
jsonpath "$.items[1].posts" == 1
jsonpath "$.items[2].posts" == 1

# an unknown tag is 404, as GET /hashtags/{tag}; limit is 1..50
GET {{host}}/hashtags/none{{run}}/related
HTTP 404

GET {{host}}/hashtags/rm{{run}}/related?limit=0
HTTP 422

GET {{host}}/hashtags/rm{{run}}/related?limit=51
HTTP 422
