# The service is running again, then the gateway is back too: the five pushes arrive.

PUT {{push}}/_mock/mode
{}
HTTP 200

GET {{host}}/users/k{{run}}_anna
HTTP 200
[Captures]
anna: jsonpath "$.id"

GET {{host}}/users/k{{run}}_anna/posts
HTTP 200
[Asserts]
jsonpath "$.items[0].like_count" == 5

GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
retry: 120
retry-interval: 500ms
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 5
