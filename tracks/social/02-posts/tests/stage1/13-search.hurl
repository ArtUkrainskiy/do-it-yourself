# Post search: filters, AND/ANY over tags, a literal substring, the author's country, media kind,
# a half-open time range, hidden authors, pagination, validation.
# Every post carries the tag s<run>, which isolates the data of this run.

POST {{host}}/users
{ "username": "s{{run}}_de", "email": "s1_{{run}}@example.com", "password": "12345678", "display_name": "U1", "country": "DE" }
HTTP 201
[Captures]
u1_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "s{{run}}_fr", "email": "s2_{{run}}@example.com", "password": "12345678", "display_name": "U2", "country": "FR" }
HTTP 201
[Captures]
u2_id: jsonpath "$.id"

POST {{host}}/users
{ "username": "s{{run}}_gone", "email": "s3_{{run}}@example.com", "password": "12345678", "display_name": "U3", "country": "DE" }
HTTP 201
[Captures]
u3_id: jsonpath "$.id"

POST {{host}}/users/s{{run}}_de/posts
{ "text": "Berlin coffee 100% arabica #s{{run}} #s{{run}}coffee", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2023-03-01T10:00:00.000Z" }
HTTP 201
[Captures]
s1: jsonpath "$.id"

POST {{host}}/users/s{{run}}_de/posts
{ "text": "Rainy day_in Berlin #s{{run}} #s{{run}}rain", "media": [{"kind": "video", "url": "https://cdn.example.com/v.mp4", "width": 1080, "height": 1920, "duration_ms": 9000}], "created_at": "2023-03-02T00:00:00.000Z" }
HTTP 201
[Captures]
s2: jsonpath "$.id"

POST {{host}}/users/s{{run}}_fr/posts
{ "text": "Paris COFFEE and croissant, 2023 at dawn #s{{run}} #s{{run}}coffee #s{{run}}paris", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "video", "url": "https://cdn.example.com/v.mp4", "width": 1080, "height": 1920, "duration_ms": 9000}], "created_at": "2023-03-03T10:00:00.000Z" }
HTTP 201
[Captures]
s3: jsonpath "$.id"

POST {{host}}/users/s{{run}}_fr/posts
{ "text": "Rainy in Paris at night #s{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2023-03-04T00:00:00.000Z" }
HTTP 201
[Captures]
s4: jsonpath "$.id"

POST {{host}}/users/s{{run}}_gone/posts
{ "text": "coffee ghost #s{{run}} #s{{run}}coffee", "media": [{"kind": "video", "url": "https://cdn.example.com/v.mp4", "width": 1080, "height": 1920, "duration_ms": 9000}], "created_at": "2023-03-05T10:00:00.000Z" }
HTTP 201
[Captures]
s5: jsonpath "$.id"

DELETE {{host}}/users/s{{run}}_gone
HTTP 200

# the deleted author's post is not found
GET {{host}}/posts
[Query]
tags: s{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].id" == "{{s4}}"
jsonpath "$.items[1].id" == "{{s3}}"
jsonpath "$.items[2].id" == "{{s2}}"
jsonpath "$.items[3].id" == "{{s1}}"

# tags: all (default)
GET {{host}}/posts
[Query]
tags: s{{run}},s{{run}}coffee
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s3}}"
jsonpath "$.items[1].id" == "{{s1}}"

GET {{host}}/posts
[Query]
tags: s{{run}}coffee,s{{run}}paris
tags_mode: all
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{s3}}"

# the same tag twice (in different case) is one tag
GET {{host}}/posts
[Query]
tags: s{{run}}coffee,S{{run}}COFFEE
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s3}}"
jsonpath "$.items[1].id" == "{{s1}}"

# tags: any, case-insensitive
GET {{host}}/posts
[Query]
tags: S{{run}}COFFEE,s{{run}}rain
tags_mode: any
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{s3}}"
jsonpath "$.items[1].id" == "{{s2}}"
jsonpath "$.items[2].id" == "{{s1}}"

# q: case-insensitive substring
GET {{host}}/posts
[Query]
tags: s{{run}}
q: coffee
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s3}}"
jsonpath "$.items[1].id" == "{{s1}}"

# q is literal: _ is not "any character" (would also match "y in" in s4)
GET {{host}}/posts
[Query]
tags: s{{run}}
q: y_in
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{s2}}"

# nor a regular expression: "." is not "any character" (would match "y in" in s4 and "y_in" in s2)
GET {{host}}/posts
[Query]
tags: s{{run}}
q: y.in
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# % is not "anything" (would also match "2023 at" in s3)
GET {{host}}/posts
[Query]
tags: s{{run}}
q: 0% a
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{s1}}"

# q is case-insensitive but accent-sensitive: "cafe" is not "café" (a separate post, filtered by author)
POST {{host}}/users/s{{run}}_de/posts
{ "text": "Un CAFÉ crème", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2023-02-01T10:00:00.000Z" }
HTTP 201
[Captures]
s6: jsonpath "$.id"

GET {{host}}/posts
[Query]
author: s{{run}}_de
q: cafe
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts
[Query]
author: s{{run}}_de
q: café
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{s6}}"

# the author, case-insensitive; an unknown or deleted author is an empty result
GET {{host}}/posts
[Query]
author: S{{run}}_FR
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s4}}"
jsonpath "$.items[1].id" == "{{s3}}"

GET {{host}}/posts
[Query]
author: nobody_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts
[Query]
author: s{{run}}_gone
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# the author's country
GET {{host}}/posts
[Query]
tags: s{{run}}
country: de
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s2}}"
jsonpath "$.items[1].id" == "{{s1}}"

# the country is the author's current one, not the one at the time of posting
PATCH {{host}}/users/s{{run}}_fr
{ "country": "DE" }
HTTP 200

GET {{host}}/posts
[Query]
tags: s{{run}}
country: FR
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/posts
[Query]
tags: s{{run}}
country: DE
HTTP 200
[Asserts]
jsonpath "$.items" count == 4

PATCH {{host}}/users/s{{run}}_fr
{ "country": "FR" }
HTTP 200

# the post has at least one video
GET {{host}}/posts
[Query]
tags: s{{run}}
media: video
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s3}}"
jsonpath "$.items[1].id" == "{{s2}}"

# the range is half-open: from <= created_at < to (s2 is exactly at from, s4 exactly at to)
GET {{host}}/posts
[Query]
tags: s{{run}}
from: 2023-03-02T00:00:00.000Z
to: 2023-03-04T00:00:00.000Z
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s3}}"
jsonpath "$.items[1].id" == "{{s2}}"

# the same instant with an offset
GET {{host}}/posts
[Query]
tags: s{{run}}
from: 2023-03-02T03:00:00+03:00
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{s4}}"
jsonpath "$.items[1].id" == "{{s3}}"
jsonpath "$.items[2].id" == "{{s2}}"

# everything together
GET {{host}}/posts
[Query]
tags: s{{run}}
country: FR
media: photo
q: paris
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{s4}}"
jsonpath "$.items[1].id" == "{{s3}}"

GET {{host}}/posts
[Query]
country: FR
media: photo
q: paris
tags_mode: any
tags: s{{run}}paris,s{{run}}rain
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{s3}}"

# pagination
GET {{host}}/posts
[Query]
tags: s{{run}}
limit: 3
HTTP 200
[Captures]
next: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.next_cursor" isString

GET {{host}}/posts
[Query]
tags: s{{run}}
limit: 3
cursor: {{next}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{s1}}"
jsonpath "$.next_cursor" == null

# pagination over three equal created_at: nobody lost or repeated
POST {{host}}/users/s{{run}}_de/posts
{ "text": "same instant #st{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2023-04-01T10:00:00.000Z" }
HTTP 201

POST {{host}}/users/s{{run}}_de/posts
{ "text": "same instant #st{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2023-04-01T10:00:00.000Z" }
HTTP 201

POST {{host}}/users/s{{run}}_de/posts
{ "text": "same instant #st{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2023-04-01T10:00:00.000Z" }
HTTP 201

GET {{host}}/posts
[Query]
tags: st{{run}}
limit: 2
HTTP 200
[Captures]
e1: jsonpath "$.items[0].id"
e2: jsonpath "$.items[1].id"
ec: jsonpath "$.next_cursor"

GET {{host}}/posts
[Query]
tags: st{{run}}
limit: 2
cursor: {{ec}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" != "{{e1}}"
jsonpath "$.items[0].id" != "{{e2}}"
jsonpath "$.next_cursor" == null

# the deleted author is back — so is the post
POST {{host}}/users/deleted/{{u3_id}}/restore
HTTP 200

GET {{host}}/posts
[Query]
tags: s{{run}}
q: COFFEE
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].id" == "{{s5}}"
jsonpath "$.items[1].id" == "{{s3}}"
jsonpath "$.items[2].id" == "{{s1}}"

# ── validation ──
GET {{host}}/posts
[Query]
q: a
HTTP 422
[Asserts]
jsonpath "$.error.fields.q" exists

GET {{host}}/posts
[Query]
tags: s{{run}}
tags_mode: some
HTTP 422

GET {{host}}/posts
[Query]
tags: a,b,c,d,e,f,g,h,i,j,k
HTTP 422
[Asserts]
jsonpath "$.error.fields.tags" exists

GET {{host}}/posts
[Query]
media: gif
HTTP 422

GET {{host}}/posts
[Query]
country: DEU
HTTP 422

GET {{host}}/posts
[Query]
from: yesterday
HTTP 422
[Asserts]
jsonpath "$.error.fields.from" exists

GET {{host}}/posts
[Query]
limit: 0
HTTP 422
