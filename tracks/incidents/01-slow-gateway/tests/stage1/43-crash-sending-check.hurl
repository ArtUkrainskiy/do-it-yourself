# The gateway has delivered that push before the kill, but nobody has read its answer. The service may send it again, with the same key:
# one push on the phone. It has to try again: it cannot know that the first attempt has worked.

PUT {{push}}/_mock/mode
{}
HTTP 200

GET {{host}}/users/i{{run}}_anna
HTTP 200
[Captures]
anna: jsonpath "$.id"

GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
retry: 120
retry-interval: 500ms
HTTP 200
[Asserts]
jsonpath "$.attempts" >= 2

GET {{push}}/_mock/pushes?user_id={{anna}}
[Options]
delay: 2s
HTTP 200
[Asserts]
jsonpath "$.delivered" count == 1
