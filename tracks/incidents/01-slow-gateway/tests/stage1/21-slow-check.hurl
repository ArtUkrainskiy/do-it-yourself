# The likes are counted; when the gateway is fast again, all 24 + 6 pushes arrive.

GET {{host}}/users/s{{run}}_anna
HTTP 200
[Captures]
anna: jsonpath "$.id"

GET {{host}}/users/s{{run}}_anna/posts
HTTP 200
[Asserts]
duration < 1000
jsonpath "$.items[0].like_count" == 24
jsonpath "$.items[0].comment_count" == 6

PUT {{push}}/_mock/mode
{}
HTTP 200

GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
retry: 120
retry-interval: 500ms
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 30
