# People who follow 50 authors: the right posts, and within 200 ms.

# three pages
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: user_10001
HTTP 200

GET {{host}}/feed
X-Viewer: user_10001
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 78 and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[0].author.username" == "user_171"
jsonpath "$.items[1].text" == "post number 86 and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[1].author.username" == "user_92"
jsonpath "$.items[10].text" == "post number 979 and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_13"
jsonpath "$.items[19].text" == "post number 1852 and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_1435"

GET {{host}}/feed?cursor={{next}}
X-Viewer: user_10001
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 1884 and some more words and some more words and some more words and some more words"
jsonpath "$.items[0].author.username" == "user_566"
jsonpath "$.items[1].text" == "post number 1896"
jsonpath "$.items[1].author.username" == "user_2512"
jsonpath "$.items[10].text" == "post number 2367 and some more words and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_3144"
jsonpath "$.items[19].text" == "post number 2711 and some more words and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_961"

GET {{host}}/feed?cursor={{next}}
X-Viewer: user_10001
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 2734 and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[0].author.username" == "user_1988"
jsonpath "$.items[1].text" == "post number 2765 and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[1].author.username" == "user_2986"
jsonpath "$.items[10].text" == "post number 3723 and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_3539"
jsonpath "$.items[19].text" == "post number 4267 and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_92"

# somebody else
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: user_12345
HTTP 200

GET {{host}}/feed
X-Viewer: user_12345
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 13 and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[0].author.username" == "user_5"
jsonpath "$.items[1].text" == "post number 163 and some more words and some more words and some more words"
jsonpath "$.items[1].author.username" == "user_2188"
jsonpath "$.items[10].text" == "post number 623 and some more words and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_5"
jsonpath "$.items[19].text" == "post number 1252 and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_2425"

GET {{host}}/feed?cursor={{next}}
X-Viewer: user_12345
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 1321 and some more words"
jsonpath "$.items[0].author.username" == "user_716"
jsonpath "$.items[1].text" == "post number 1350 and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[1].author.username" == "user_479"
jsonpath "$.items[10].text" == "post number 1768"
jsonpath "$.items[10].author.username" == "user_1872"
jsonpath "$.items[19].text" == "post number 2573 and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_163"

# and one more
# (the first request only warms the cache)
GET {{host}}/feed
X-Viewer: User_14000
HTTP 200

GET {{host}}/feed
X-Viewer: User_14000
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 73 and some more words"
jsonpath "$.items[0].author.username" == "user_55"
jsonpath "$.items[1].text" == "post number 74 and some more words and some more words"
jsonpath "$.items[1].author.username" == "user_2159"
jsonpath "$.items[10].text" == "post number 863 and some more words and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[10].author.username" == "user_529"
jsonpath "$.items[19].text" == "post number 1768"
jsonpath "$.items[19].author.username" == "user_1872"

GET {{host}}/feed?cursor={{next}}
X-Viewer: User_14000
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
duration < 200
jsonpath "$.items" count == 20
jsonpath "$.items[0].text" == "post number 1840"
jsonpath "$.items[0].author.username" == "user_134"
jsonpath "$.items[1].text" == "post number 1902 and some more words and some more words and some more words and some more words and some more words and some more words"
jsonpath "$.items[1].author.username" == "user_1003"
jsonpath "$.items[10].text" == "post number 2760"
jsonpath "$.items[10].author.username" == "user_2396"
jsonpath "$.items[19].text" == "post number 3451 and some more words and some more words and some more words"
jsonpath "$.items[19].author.username" == "user_2791"
