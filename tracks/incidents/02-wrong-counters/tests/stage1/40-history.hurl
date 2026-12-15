# Posts from before your release. Nothing is sent here, only read: the numbers have to be right already.
# If you have tried several migrations, start from the old data: ./poly app reset

# a healthy post
GET {{host}}/posts/bea404ee-b42e-d203-9eda-3253b6b79819/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/bea404ee-b42e-d203-9eda-3253b6b79819/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/bea404ee-b42e-d203-9eda-3253b6b79819
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# likes lost
GET {{host}}/posts/156b7c6b-9866-7d2d-c2d1-29fa11fc2671/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/156b7c6b-9866-7d2d-c2d1-29fa11fc2671/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/156b7c6b-9866-7d2d-c2d1-29fa11fc2671
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# a comment lost
GET {{host}}/posts/86c07e98-320e-1d33-f05c-29dbb1b91bb8/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/86c07e98-320e-1d33-f05c-29dbb1b91bb8/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/86c07e98-320e-1d33-f05c-29dbb1b91bb8
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# one comment too many
GET {{host}}/posts/2d36c714-8002-9291-2317-1e284ea097ef/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/2d36c714-8002-9291-2317-1e284ea097ef/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/2d36c714-8002-9291-2317-1e284ea097ef
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# the same person twice in the list
GET {{host}}/posts/1c7d3580-1f04-0b94-e882-f13b2d66f8e6/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/1c7d3580-1f04-0b94-e882-f13b2d66f8e6/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/1c7d3580-1f04-0b94-e882-f13b2d66f8e6
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# likes lost
GET {{host}}/posts/7b2b93e6-c959-4372-fbeb-640799b2ca21/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/7b2b93e6-c959-4372-fbeb-640799b2ca21/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/7b2b93e6-c959-4372-fbeb-640799b2ca21
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# less than zero
GET {{host}}/posts/6e463c89-1f8a-4db8-36e1-8c3ffdced6ae/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/6e463c89-1f8a-4db8-36e1-8c3ffdced6ae/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/6e463c89-1f8a-4db8-36e1-8c3ffdced6ae
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# twice in the list and likes lost
GET {{host}}/posts/37ef5a8f-214b-f8ad-3f24-f54b7a49b8cc/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/37ef5a8f-214b-f8ad-3f24-f54b7a49b8cc/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/37ef5a8f-214b-f8ad-3f24-f54b7a49b8cc
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# both comment errors
GET {{host}}/posts/5516a55a-a48d-e833-52c4-7f67ace82fc0/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/5516a55a-a48d-e833-52c4-7f67ace82fc0/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/5516a55a-a48d-e833-52c4-7f67ace82fc0
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# likes lost
GET {{host}}/posts/11fbdde3-afbe-1630-53a3-fd171ed8713f/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/11fbdde3-afbe-1630-53a3-fd171ed8713f/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/11fbdde3-afbe-1630-53a3-fd171ed8713f
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# twice in the list
GET {{host}}/posts/79db6460-5ad0-782d-0866-0ff67892d60d/likes
HTTP 200
[Asserts]
jsonpath "$.items" count == 10

GET {{host}}/posts/79db6460-5ad0-782d-0866-0ff67892d60d/comments
HTTP 200
[Asserts]
jsonpath "$.items" count == 3

GET {{host}}/posts/79db6460-5ad0-782d-0866-0ff67892d60d
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
jsonpath "$.comment_count" == 3

# the first like is the real one: this person was the first, the second like came after somebody else's
GET {{host}}/posts/1c7d3580-1f04-0b94-e882-f13b2d66f8e6/likes
HTTP 200
[Asserts]
jsonpath "$.items[0].username" == "user_364"
jsonpath "$.items[*].username" count == 10

# five posts with ten likes each (these authors have posts with each kind of damage)
GET {{host}}/users/user_38
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 5
jsonpath "$.likes_received" == 50

GET {{host}}/users/user_42
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 5
jsonpath "$.likes_received" == 50

GET {{host}}/users/user_51
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 5
jsonpath "$.likes_received" == 50

GET {{host}}/users/user_75
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 5
jsonpath "$.likes_received" == 50

GET {{host}}/users/user_999
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 5
jsonpath "$.likes_received" == 50

GET {{host}}/users/user_851
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 5
jsonpath "$.likes_received" == 50

GET {{host}}/users/user_2
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 5
jsonpath "$.likes_received" == 50

# a history post still works
POST {{host}}/users
{ "username": "h{{run}}_bob", "display_name": "bob" }
HTTP 201

POST {{host}}/posts/027f10d1-1145-550e-2cd8-0125a88a2005/likes
X-Viewer: h{{run}}_bob
HTTP 201
[Asserts]
jsonpath "$.like_count" == 11

DELETE {{host}}/posts/027f10d1-1145-550e-2cd8-0125a88a2005/likes
X-Viewer: h{{run}}_bob
HTTP 200
[Asserts]
jsonpath "$.like_count" == 10
