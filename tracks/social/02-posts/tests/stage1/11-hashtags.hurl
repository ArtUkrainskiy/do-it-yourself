# Hashtags: parsing rules, normalisation, counters with edits/deletes/hidden authors, autocomplete.
# Tags carry the run suffix, so counters are not affected by other runs.

POST {{host}}/users
{ "username": "h{{run}}_a", "email": "h1_{{run}}@example.com", "password": "12345678", "display_name": "A", "country": "DE" }
HTTP 201

POST {{host}}/users
{ "username": "h{{run}}_b", "email": "h2_{{run}}@example.com", "password": "12345678", "display_name": "B", "country": "FR" }
HTTP 201
[Captures]
b_id: jsonpath "$.id"

# ── parsing ──
# coffee-shop → coffee (dup); #2024 has no letter; a#x is inside a word; ##double → double; #c++ → c;
# КОФЕ → кофе; Café and cafe are different tags
POST {{host}}/users/h{{run}}_a/posts
{ "text": "Morning #Coffee{{run}} at the #coffee{{run}}-shop, #КОФЕ{{run}} and #Café{{run}} vs #cafe{{run}} #2024 a#x{{run}} ##double{{run}} #c{{run}}++",
  "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p1: jsonpath "$.id"
p1_at: jsonpath "$.created_at"
[Asserts]
jsonpath "$.hashtags" count == 6
jsonpath "$.hashtags[0]" == "coffee{{run}}"
jsonpath "$.hashtags[1]" == "кофе{{run}}"
jsonpath "$.hashtags[2]" == "café{{run}}"
jsonpath "$.hashtags[3]" == "cafe{{run}}"
jsonpath "$.hashtags[4]" == "double{{run}}"
jsonpath "$.hashtags[5]" == "c{{run}}"

# 51 characters is not a hashtag, 50 is; letters, digits and _ belong to the tag; a tag at the very start
POST {{host}}/users/h{{run}}_a/posts
{ "text": "#first_{{run}}2 #xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx #yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy. (#in{{run}}brackets)", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Asserts]
jsonpath "$.hashtags" count == 3
jsonpath "$.hashtags[0]" == "first_{{run}}2"
jsonpath "$.hashtags[1]" == "yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy"
jsonpath "$.hashtags[2]" == "in{{run}}brackets"

# marks are tag characters (नमस्ते is whole); "#a#b" is one tag; ² is not a decimal digit and ends the tag;
# 50 Cyrillic letters are 50 characters, not 100 bytes
POST {{host}}/users/h{{run}}_a/posts
{ "text": "#नमस्ते{{run}} #hab{{run}}#hb{{run}} #hsup{{run}}²y #жжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжж #жжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжж", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Asserts]
jsonpath "$.hashtags" count == 4
jsonpath "$.hashtags[0]" == "नमस्ते{{run}}"
jsonpath "$.hashtags[1]" == "hab{{run}}"
jsonpath "$.hashtags[2]" == "hsup{{run}}"
jsonpath "$.hashtags[3]" == "жжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжж"

# 30 hashtags is fine, 31 is not
POST {{host}}/users/h{{run}}_a/posts
{ "text": "#t1 #t2 #t3 #t4 #t5 #t6 #t7 #t8 #t9 #t10 #t11 #t12 #t13 #t14 #t15 #t16 #t17 #t18 #t19 #t20 #t21 #t22 #t23 #t24 #t25 #t26 #t27 #t28 #t29 #t30", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Asserts]
jsonpath "$.hashtags" count == 30

POST {{host}}/users/h{{run}}_a/posts
{ "text": "#t1 #t2 #t3 #t4 #t5 #t6 #t7 #t8 #t9 #t10 #t11 #t12 #t13 #t14 #t15 #t16 #t17 #t18 #t19 #t20 #t21 #t22 #t23 #t24 #t25 #t26 #t27 #t28 #t29 #t30 #t31", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 422
[Asserts]
jsonpath "$.error.fields.text" exists

# a failed request creates no hashtag either
POST {{host}}/users/h{{run}}_a/posts
{ "text": "#fail{{run}}", "media": [] }
HTTP 422

GET {{host}}/hashtags/fail{{run}}
HTTP 404

# ── the hashtag and its counter ──
POST {{host}}/users/h{{run}}_a/posts
{ "text": "again #coffee{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"
p2_at: jsonpath "$.created_at"

POST {{host}}/users/h{{run}}_b/posts
{ "text": "#COFFEE{{run}} in Paris, years ago", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2021-06-01T00:00:00.000Z" }
HTTP 201

# case-insensitive in the path; last_post_at is the latest created_at, not the latest insert
GET {{host}}/hashtags/COFFEE{{run}}
HTTP 200
[Asserts]
jsonpath "$.tag" == "coffee{{run}}"
jsonpath "$.post_count" == 3
jsonpath "$.last_post_at" == "{{p2_at}}"

# non-Latin tags in the path are percent-encoded UTF-8; upper case КОФЕ finds кофе
GET {{host}}/hashtags/%D0%9A%D0%9E%D0%A4%D0%95{{run}}
HTTP 200
[Asserts]
jsonpath "$.tag" == "кофе{{run}}"
jsonpath "$.post_count" == 1

GET {{host}}/hashtags/caf%C3%A9{{run}}
HTTP 200
[Asserts]
jsonpath "$.tag" == "café{{run}}"
jsonpath "$.post_count" == 1

GET {{host}}/hashtags/cafe{{run}}
HTTP 200
[Asserts]
jsonpath "$.tag" == "cafe{{run}}"
jsonpath "$.post_count" == 1

GET {{host}}/hashtags/nope{{run}}
HTTP 404

# an edit re-extracts hashtags
PATCH {{host}}/posts/{{p2}}
{ "text": "switched to #tea{{run}}" }
HTTP 200
[Asserts]
jsonpath "$.hashtags" count == 1
jsonpath "$.hashtags[0]" == "tea{{run}}"

GET {{host}}/hashtags/coffee{{run}}
HTTP 200
[Asserts]
jsonpath "$.post_count" == 2

GET {{host}}/hashtags/tea{{run}}
HTTP 200
[Asserts]
jsonpath "$.post_count" == 1

# last_post_at follows deletions too
POST {{host}}/users/h{{run}}_a/posts
{ "text": "newest #coffee{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p3: jsonpath "$.id"
p3_at: jsonpath "$.created_at"

GET {{host}}/hashtags/coffee{{run}}
HTTP 200
[Asserts]
jsonpath "$.last_post_at" == "{{p3_at}}"

DELETE {{host}}/posts/{{p3}}
HTTP 204

GET {{host}}/hashtags/coffee{{run}}
HTTP 200
[Asserts]
jsonpath "$.post_count" == 2
jsonpath "$.last_post_at" == "{{p1_at}}"

# a deleted post takes its tags with it, from autocomplete too
DELETE {{host}}/posts/{{p2}}
HTTP 204

GET {{host}}/hashtags/tea{{run}}
HTTP 404

GET {{host}}/hashtags
[Query]
prefix: tea{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# posts of a deleted author do not count, and count again after restore
DELETE {{host}}/users/h{{run}}_b
HTTP 200

GET {{host}}/hashtags/coffee{{run}}
HTTP 200
[Asserts]
jsonpath "$.post_count" == 1

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

GET {{host}}/hashtags/coffee{{run}}
HTTP 200
[Asserts]
jsonpath "$.post_count" == 2

# ── autocomplete ──
# k…apple: 3 posts, k…avocado: 3, k…apricot: 1, k…_x: 1 (b's post)
POST {{host}}/users/h{{run}}_a/posts
{ "text": "#k{{run}}apple #k{{run}}avocado #k{{run}}apricot", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201

POST {{host}}/users/h{{run}}_a/posts
{ "text": "#k{{run}}apple #k{{run}}avocado", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201

POST {{host}}/users/h{{run}}_b/posts
{ "text": "#k{{run}}apple #k{{run}}avocado #k{{run}}_x", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201

# post_count desc, then tag asc
GET {{host}}/hashtags
[Query]
prefix: K{{run}}A
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].tag" == "k{{run}}apple"
jsonpath "$.items[0].post_count" == 3
jsonpath "$.items[1].tag" == "k{{run}}avocado"
jsonpath "$.items[2].tag" == "k{{run}}apricot"
jsonpath "$.items[2].post_count" == 1

GET {{host}}/hashtags
[Query]
prefix: k{{run}}a
limit: 2
HTTP 200
[Asserts]
jsonpath "$.items" count == 2

# _ is literal: k…_ finds only k…_x
GET {{host}}/hashtags
[Query]
prefix: k{{run}}_
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].tag" == "k{{run}}_x"

# a hidden author's posts are not counted
DELETE {{host}}/users/h{{run}}_b
HTTP 200

GET {{host}}/hashtags
[Query]
prefix: k{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].post_count" == 2
jsonpath "$.items[*].tag" not contains "k{{run}}_x"

POST {{host}}/users/deleted/{{b_id}}/restore
HTTP 200

GET {{host}}/hashtags
HTTP 422

GET {{host}}/hashtags
[Query]
prefix: k
limit: 0
HTTP 422
