# People search: username prefix or a word of the display name; exact match, then followed, then popular.

POST {{host}}/users
{ "username": "pp{{run}}_v", "email": "pp{{run}}_v@example.com", "password": "12345678", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_ann", "email": "pp{{run}}_ann@example.com", "password": "12345678", "display_name": "Ann Lee" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_anna", "email": "pp{{run}}_anna@example.com", "password": "12345678", "display_name": "Anna K" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_annb", "email": "pp{{run}}_annb@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_annc", "email": "pp{{run}}_annc@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

PATCH {{host}}/users/pp{{run}}_annc
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "pp{{run}}_x1", "email": "pp{{run}}_x1@example.com", "password": "12345678", "display_name": "Xi pp{{run}}_annie" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_nomatch", "email": "pp{{run}}_nomatch@example.com", "password": "12345678", "display_name": "zzpp{{run}}_ann Nomatch" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_annd", "email": "pp{{run}}_annd@example.com", "password": "12345678", "display_name": "D" }
HTTP 201
[Captures]
annd_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "pp{{run}}_annx", "email": "pp{{run}}_annx@example.com", "password": "12345678", "display_name": "X" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_anny", "email": "pp{{run}}_anny@example.com", "password": "12345678", "display_name": "Y" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_f1", "email": "pp{{run}}_f1@example.com", "password": "12345678", "display_name": "F1" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_f2", "email": "pp{{run}}_f2@example.com", "password": "12345678", "display_name": "F2" }
HTTP 201

POST {{host}}/users
{ "username": "pp{{run}}_f3", "email": "pp{{run}}_f3@example.com", "password": "12345678", "display_name": "F3" }
HTTP 201

# followers: anna 2, x1 1 (v follows x1)
POST {{host}}/users/pp{{run}}_anna/followers
X-Viewer: pp{{run}}_f1
HTTP 201

POST {{host}}/users/pp{{run}}_anna/followers
X-Viewer: pp{{run}}_f2
HTTP 201

POST {{host}}/users/pp{{run}}_x1/followers
X-Viewer: pp{{run}}_v
HTTP 201

# annd is deleted, annx blocks v, v blocks anny
DELETE {{host}}/users/pp{{run}}_annd
HTTP 200

PUT {{host}}/users/pp{{run}}_annx/blocks/pp{{run}}_v
X-Viewer: pp{{run}}_annx
HTTP 204

PUT {{host}}/users/pp{{run}}_v/blocks/pp{{run}}_anny
X-Viewer: pp{{run}}_v
HTTP 204

# v: the exact match, then the followed x1 (by a word of the display name), then by followers, then by username
GET {{host}}/search/users
X-Viewer: pp{{run}}_v
[Query]
q: pp{{run}}_ann
HTTP 200
[Asserts]
jsonpath "$.items" count == 5
jsonpath "$.items[0].username" == "pp{{run}}_ann"
jsonpath "$.items[1].username" == "pp{{run}}_x1"
jsonpath "$.items[2].username" == "pp{{run}}_anna"
jsonpath "$.items[3].username" == "pp{{run}}_annb"
jsonpath "$.items[4].username" == "pp{{run}}_annc"
jsonpath "$.items[1].followed_by_me" == true
jsonpath "$.items[1].followers_count" == 1
jsonpath "$.items[2].followers_count" == 2
jsonpath "$.items[2].followed_by_me" == false
jsonpath "$.items[4].is_private" == true
jsonpath "$.items[1].display_name" == "Xi pp{{run}}_annie"

# anonymous: no followed part; annx and anny are found again
GET {{host}}/search/users
[Query]
q: pp{{run}}_ann
HTTP 200
[Asserts]
jsonpath "$.items" count == 7
jsonpath "$.items[0].username" == "pp{{run}}_ann"
jsonpath "$.items[1].username" == "pp{{run}}_anna"
jsonpath "$.items[2].username" == "pp{{run}}_x1"
jsonpath "$.items[3].username" == "pp{{run}}_annb"
jsonpath "$.items[4].username" == "pp{{run}}_annc"
jsonpath "$.items[5].username" == "pp{{run}}_annx"
jsonpath "$.items[6].username" == "pp{{run}}_anny"
jsonpath "$.items[*].followed_by_me" not includes true

# case-insensitive
GET {{host}}/search/users
X-Viewer: pp{{run}}_v
[Query]
q: PP{{run}}_ANN
HTTP 200
[Asserts]
jsonpath "$.items" count == 5
jsonpath "$.items[0].username" == "pp{{run}}_ann"
jsonpath "$.items[1].username" == "pp{{run}}_x1"
jsonpath "$.items[2].username" == "pp{{run}}_anna"
jsonpath "$.items[3].username" == "pp{{run}}_annb"
jsonpath "$.items[4].username" == "pp{{run}}_annc"

# a longer prefix; the exact match of another user
GET {{host}}/search/users
X-Viewer: pp{{run}}_v
[Query]
q: pp{{run}}_anna
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "pp{{run}}_anna"

GET {{host}}/search/users
[Query]
q: PP{{run}}_ANNB
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "pp{{run}}_annb"

# a word must start with q: "zz..." does not match; the second word of the display name does
GET {{host}}/search/users
[Query]
q: pp{{run}}_anni
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "pp{{run}}_x1"

GET {{host}}/search/users
[Query]
q: pp{{run}}_ann%
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/search/users
[Query]
q: pp{{run}}\\_ann
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# limit
GET {{host}}/search/users
X-Viewer: pp{{run}}_v
[Query]
q: pp{{run}}_ann
limit: 2
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "pp{{run}}_ann"
jsonpath "$.items[1].username" == "pp{{run}}_x1"

# followers change the order: annc gets 3 (approved requests)
POST {{host}}/users/pp{{run}}_annc/followers
X-Viewer: pp{{run}}_f1
HTTP 202

POST {{host}}/users/pp{{run}}_annc/followers
X-Viewer: pp{{run}}_f2
HTTP 202

POST {{host}}/users/pp{{run}}_annc/followers
X-Viewer: pp{{run}}_f3
HTTP 202

# requests are not followers: the order does not change yet
GET {{host}}/search/users
[Query]
q: pp{{run}}_ann
HTTP 200
[Asserts]
jsonpath "$.items" count == 7
jsonpath "$.items[0].username" == "pp{{run}}_ann"
jsonpath "$.items[1].username" == "pp{{run}}_anna"
jsonpath "$.items[2].username" == "pp{{run}}_x1"
jsonpath "$.items[3].username" == "pp{{run}}_annb"
jsonpath "$.items[4].username" == "pp{{run}}_annc"
jsonpath "$.items[5].username" == "pp{{run}}_annx"
jsonpath "$.items[6].username" == "pp{{run}}_anny"

POST {{host}}/users/pp{{run}}_annc/follow-requests/pp{{run}}_f1/approve
X-Viewer: pp{{run}}_annc
HTTP 200

POST {{host}}/users/pp{{run}}_annc/follow-requests/pp{{run}}_f2/approve
X-Viewer: pp{{run}}_annc
HTTP 200

POST {{host}}/users/pp{{run}}_annc/follow-requests/pp{{run}}_f3/approve
X-Viewer: pp{{run}}_annc
HTTP 200

GET {{host}}/search/users
[Query]
q: pp{{run}}_ann
HTTP 200
[Asserts]
jsonpath "$.items" count == 7
jsonpath "$.items[0].username" == "pp{{run}}_ann"
jsonpath "$.items[1].username" == "pp{{run}}_annc"
jsonpath "$.items[2].username" == "pp{{run}}_anna"
jsonpath "$.items[3].username" == "pp{{run}}_x1"
jsonpath "$.items[4].username" == "pp{{run}}_annb"
jsonpath "$.items[5].username" == "pp{{run}}_annx"
jsonpath "$.items[6].username" == "pp{{run}}_anny"

# a restored user is found again
POST {{host}}/users/deleted/{{annd_id}}/restore
HTTP 200

GET {{host}}/search/users
[Query]
q: pp{{run}}_ann
HTTP 200
[Asserts]
jsonpath "$.items" count == 8
jsonpath "$.items[0].username" == "pp{{run}}_ann"
jsonpath "$.items[1].username" == "pp{{run}}_annc"
jsonpath "$.items[2].username" == "pp{{run}}_anna"
jsonpath "$.items[3].username" == "pp{{run}}_x1"
jsonpath "$.items[4].username" == "pp{{run}}_annb"
jsonpath "$.items[5].username" == "pp{{run}}_annd"
jsonpath "$.items[6].username" == "pp{{run}}_annx"
jsonpath "$.items[7].username" == "pp{{run}}_anny"

# validation
GET {{host}}/search/users
HTTP 422

GET {{host}}/search/users
[Query]
q: 
HTTP 422

GET {{host}}/search/users
[Query]
q: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
HTTP 422

GET {{host}}/search/users
[Query]
q: pp{{run}}_ann
limit: 0
HTTP 422

GET {{host}}/search/users
[Query]
q: pp{{run}}_ann
limit: 51
HTTP 422

GET {{host}}/search/users
X-Viewer: nobody_{{run}}
[Query]
q: pp{{run}}_ann
HTTP 401

