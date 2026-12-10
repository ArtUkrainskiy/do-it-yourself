# Author statistics: weeks without posts, period edges, UTC days, streak ties, top-5 hashtags.

POST {{host}}/users
{ "username": "st{{run}}", "email": "st_{{run}}@example.com", "password": "12345678", "display_name": "Stats" }
HTTP 201
[Captures]
uid: jsonpath "$.id"

# the period is 2024-01-03 (Wed) .. 2024-01-23 (Tue)
POST {{host}}/users/st{{run}}/posts
{ "text": "before the period #a{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-02T23:59:59.999Z" }
HTTP 201

POST {{host}}/users/st{{run}}/posts
{ "text": "first day #a{{run}} #b{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-03T00:00:00.000Z" }
HTTP 201

POST {{host}}/users/st{{run}}/posts
{ "text": "#a{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-04T12:00:00.000Z" }
HTTP 201

POST {{host}}/users/st{{run}}/posts
{ "text": "#b{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-05T23:59:59.999Z" }
HTTP 201

# 01:00 in Moscow on the 6th is 22:00 UTC on the 5th: the streak is 3 days (3–5 Jan), not 4
POST {{host}}/users/st{{run}}/posts
{ "text": "#e{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-06T01:00:00+03:00" }
HTTP 201

# 01:00 on Monday 8 Jan in Moscow is still Sunday 7 Jan in UTC: the week of 1 Jan, and the week of 8 Jan stays empty
POST {{host}}/users/st{{run}}/posts
{ "text": "sunday night", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-08T01:00:00+03:00" }
HTTP 201

POST {{host}}/users/st{{run}}/posts
{ "text": "#c{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-15T08:00:00.000Z" }
HTTP 201

POST {{host}}/users/st{{run}}/posts
{ "text": "#c{{run}} twice a day", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-15T09:00:00.000Z" }
HTTP 201

POST {{host}}/users/st{{run}}/posts
{ "text": "#c{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-16T09:00:00.000Z" }
HTTP 201

POST {{host}}/users/st{{run}}/posts
{ "text": "#a{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-17T09:00:00.000Z" }
HTTP 201

POST {{host}}/users/st{{run}}/posts
{ "text": "last day #d{{run}} #e{{run}} #f{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-23T23:59:59.999Z" }
HTTP 201
[Captures]
last: jsonpath "$.id"

POST {{host}}/users/st{{run}}/posts
{ "text": "after the period #d{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-01-24T00:00:00.000Z" }
HTTP 201

GET {{host}}/users/st{{run}}/stats
[Query]
from: 2024-01-03
to: 2024-01-23
HTTP 200
[Asserts]
jsonpath "$.username" == "st{{run}}"
jsonpath "$.from" == "2024-01-03"
jsonpath "$.to" == "2024-01-23"
jsonpath "$.posts" == 10
jsonpath "$.by_week" count == 4
jsonpath "$.by_week[0].week" == "2024-01-01"
jsonpath "$.by_week[0].posts" == 5
jsonpath "$.by_week[1].week" == "2024-01-08"
jsonpath "$.by_week[1].posts" == 0
jsonpath "$.by_week[2].week" == "2024-01-15"
jsonpath "$.by_week[2].posts" == 4
jsonpath "$.by_week[3].week" == "2024-01-22"
jsonpath "$.by_week[3].posts" == 1
# a: 3, c: 3, b: 2, e: 2, then d and f with 1 — only 5; equal counts are ordered by tag
jsonpath "$.top_hashtags" count == 5
jsonpath "$.top_hashtags[0].tag" == "a{{run}}"
jsonpath "$.top_hashtags[0].posts" == 3
jsonpath "$.top_hashtags[1].tag" == "c{{run}}"
jsonpath "$.top_hashtags[1].posts" == 3
jsonpath "$.top_hashtags[2].tag" == "b{{run}}"
jsonpath "$.top_hashtags[2].posts" == 2
jsonpath "$.top_hashtags[3].tag" == "e{{run}}"
jsonpath "$.top_hashtags[3].posts" == 2
jsonpath "$.top_hashtags[4].tag" == "d{{run}}"
jsonpath "$.top_hashtags[4].posts" == 1
# two runs of 3 days (3–5 and 15–17 Jan): the latest one wins
jsonpath "$.longest_streak.days" == 3
jsonpath "$.longest_streak.from" == "2024-01-15"
jsonpath "$.longest_streak.to" == "2024-01-17"

# one day; the username is case-insensitive
GET {{host}}/users/ST{{run}}/stats
[Query]
from: 2024-01-15
to: 2024-01-15
HTTP 200
[Asserts]
jsonpath "$.username" == "st{{run}}"
jsonpath "$.posts" == 2
jsonpath "$.by_week" count == 1
jsonpath "$.by_week[0].week" == "2024-01-15"
jsonpath "$.by_week[0].posts" == 2
jsonpath "$.top_hashtags" count == 1
jsonpath "$.longest_streak.days" == 1
jsonpath "$.longest_streak.from" == "2024-01-15"
jsonpath "$.longest_streak.to" == "2024-01-15"

# no posts in the period: all weeks with zeros, no streak
GET {{host}}/users/st{{run}}/stats
[Query]
from: 2023-01-01
to: 2023-01-10
HTTP 200
[Asserts]
jsonpath "$.posts" == 0
jsonpath "$.by_week" count == 3
jsonpath "$.by_week[0].week" == "2022-12-26"
jsonpath "$.by_week[0].posts" == 0
jsonpath "$.by_week[2].week" == "2023-01-09"
jsonpath "$.top_hashtags" count == 0
jsonpath "$.longest_streak" == null

# the period may be a whole leap year (366 days) …
GET {{host}}/users/st{{run}}/stats
[Query]
from: 2024-01-01
to: 2024-12-31
HTTP 200
[Asserts]
jsonpath "$.posts" == 12
jsonpath "$.by_week" count == 53

# … but not 367 days
GET {{host}}/users/st{{run}}/stats
[Query]
from: 2024-01-01
to: 2025-01-01
HTTP 422

# a deleted post no longer counts
DELETE {{host}}/posts/{{last}}
HTTP 204

GET {{host}}/users/st{{run}}/stats
[Query]
from: 2024-01-03
to: 2024-01-23
HTTP 200
[Asserts]
jsonpath "$.posts" == 9
jsonpath "$.by_week[3].posts" == 0
jsonpath "$.top_hashtags" count == 4
jsonpath "$.longest_streak.from" == "2024-01-15"

# ── validation and missing authors ──
GET {{host}}/users/st{{run}}/stats
[Query]
from: 2024-01-23
to: 2024-01-03
HTTP 422

GET {{host}}/users/st{{run}}/stats
[Query]
to: 2024-01-23
HTTP 422
[Asserts]
jsonpath "$.error.fields.from" exists

GET {{host}}/users/st{{run}}/stats
[Query]
from: 2024-02-30
to: 2024-03-01
HTTP 422

GET {{host}}/users/nobody_{{run}}/stats
[Query]
from: 2024-01-01
to: 2024-01-02
HTTP 404

DELETE {{host}}/users/st{{run}}
HTTP 200

GET {{host}}/users/st{{run}}/stats
[Query]
from: 2024-01-03
to: 2024-01-23
HTTP 404
