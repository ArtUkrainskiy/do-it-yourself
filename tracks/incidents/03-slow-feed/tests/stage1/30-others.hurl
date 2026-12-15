# The other readers: the right posts, and within 200 ms.

# follows three authors who wrote five posts each, long ago
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: user_6001
HTTP 200

GET {{host}}/feed
X-Viewer: user_6001
HTTP 200
[Asserts]
duration < 200
jsonpath "$.items" count == 15
jsonpath "$.items[0].text" == "an old post"
jsonpath "$.items[0].author.username" == "user_4005"
jsonpath "$.items[1].text" == "an old post"
jsonpath "$.items[1].author.username" == "user_4005"
jsonpath "$.items[7].text" == "an old post"
jsonpath "$.items[7].author.username" == "user_4006"
jsonpath "$.items[14].text" == "an old post"
jsonpath "$.items[14].author.username" == "user_4007"
jsonpath "$.next_cursor" == null

# the same
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: user_6077
HTTP 200

GET {{host}}/feed
X-Viewer: user_6077
HTTP 200
[Asserts]
duration < 200
jsonpath "$.items" count == 15
jsonpath "$.items[0].text" == "an old post"
jsonpath "$.items[0].author.username" == "user_4033"
jsonpath "$.items[1].text" == "an old post"
jsonpath "$.items[1].author.username" == "user_4033"
jsonpath "$.items[7].text" == "an old post"
jsonpath "$.items[7].author.username" == "user_4034"
jsonpath "$.items[14].text" == "an old post"
jsonpath "$.items[14].author.username" == "user_4035"
jsonpath "$.next_cursor" == null

# follows 3,000 authors
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: user_5001
HTTP 200

GET {{host}}/feed
X-Viewer: user_5001
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 1 and some more words"
jsonpath "$.items[0].author.username" == "user_1528"
jsonpath "$.items[1].text" == "post number 2 and some more words and some more words"
jsonpath "$.items[1].author.username" == "user_223"
jsonpath "$.items[10].text" == "post number 12 and some more words and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_694"
jsonpath "$.items[19].text" == "post number 23 and some more words and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_185"

GET {{host}}/feed?cursor={{next}}
X-Viewer: user_5001
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 24"
jsonpath "$.items[0].author.username" == "user_2775"
jsonpath "$.items[1].text" == "post number 25 and some more words"
jsonpath "$.items[1].author.username" == "user_814"
jsonpath "$.items[10].text" == "post number 35 and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_1594"
jsonpath "$.items[19].text" == "post number 46 and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_739"

GET {{host}}/feed?cursor={{next}}
X-Viewer: user_5001
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 47 and some more words and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[0].author.username" == "User_10"
jsonpath "$.items[1].text" == "post number 48"
jsonpath "$.items[1].author.username" == "user_1773"
jsonpath "$.items[10].text" == "post number 59 and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_862"
jsonpath "$.items[19].text" == "post number 69 and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_1661"

# the same
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: user_5013
HTTP 200

GET {{host}}/feed
X-Viewer: user_5013
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 1 and some more words"
jsonpath "$.items[0].author.username" == "user_1528"
jsonpath "$.items[1].text" == "post number 2 and some more words and some more words"
jsonpath "$.items[1].author.username" == "user_223"
jsonpath "$.items[10].text" == "post number 12 and some more words and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_694"
jsonpath "$.items[19].text" == "post number 23 and some more words and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_185"

GET {{host}}/feed?cursor={{next}}
X-Viewer: user_5013
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 24"
jsonpath "$.items[0].author.username" == "user_2775"
jsonpath "$.items[1].text" == "post number 25 and some more words"
jsonpath "$.items[1].author.username" == "user_814"
jsonpath "$.items[10].text" == "post number 35 and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_1594"
jsonpath "$.items[19].text" == "post number 46 and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_739"

# follows nobody yet
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: user_7001
HTTP 200

GET {{host}}/feed
X-Viewer: user_7001
HTTP 200
[Asserts]
duration < 200
jsonpath "$.items" count == 0
jsonpath "$.next_cursor" == null

# the same
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: user_7777
HTTP 200

GET {{host}}/feed
X-Viewer: user_7777
HTTP 200
[Asserts]
duration < 200
jsonpath "$.items" count == 0
jsonpath "$.next_cursor" == null
