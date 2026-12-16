# Answers with next to nothing in them: what does every request pay, before it does its own work?

# nobody is followed: an empty feed
GET {{host}}/feed
X-Viewer: user_7002
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/feed
X-Viewer: user_7778
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# somebody who has never written
GET {{host}}/users/user_7003
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 0

GET {{host}}/users/USER_7779
HTTP 200
[Asserts]
jsonpath "$.posts_count" == 0
