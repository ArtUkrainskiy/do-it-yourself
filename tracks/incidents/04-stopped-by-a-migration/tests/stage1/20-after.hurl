# After the release on a working day: both versions answer, and what the old posts had is still there.
GET {{host}}/health
HTTP 200

GET {{host2}}/health
HTTP 200

GET {{host2}}/posts/active
HTTP 200
[Asserts]
jsonpath "$.items" count == 20

GET {{host2}}/posts/9c5dac0e-d2a4-78ad-9c17-19f01a840b11
HTTP 200
[Captures]
created: jsonpath "$.created_at"
[Asserts]
jsonpath "$.last_activity_at" == "{{created}}"
