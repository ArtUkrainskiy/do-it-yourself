# Visibility of posts: private accounts, followers, blocks in both directions; counters count public authors only.

POST {{host}}/users
{ "username": "v{{run}}_pub", "email": "v{{run}}_pub@example.com", "password": "12345678", "display_name": "UB" }
HTTP 201

POST {{host}}/users
{ "username": "v{{run}}_priv", "email": "v{{run}}_priv@example.com", "password": "12345678", "display_name": "IV" }
HTTP 201

PATCH {{host}}/users/v{{run}}_priv
{ "is_private": true }
HTTP 200

POST {{host}}/users
{ "username": "v{{run}}_fol", "email": "v{{run}}_fol@example.com", "password": "12345678", "display_name": "OL" }
HTTP 201

POST {{host}}/users
{ "username": "v{{run}}_out", "email": "v{{run}}_out@example.com", "password": "12345678", "display_name": "UT" }
HTTP 201

POST {{host}}/users
{ "username": "v{{run}}_blk", "email": "v{{run}}_blk@example.com", "password": "12345678", "display_name": "LK" }
HTTP 201

POST {{host}}/users
{ "username": "v{{run}}_pend", "email": "v{{run}}_pend@example.com", "password": "12345678", "display_name": "ND" }
HTTP 201

POST {{host}}/users/v{{run}}_pub/posts
{ "text": "pub #v{{run}} #w{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-06-01T10:00:00.000Z" }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/users/v{{run}}_priv/posts
{ "text": "priv one #v{{run}} #x{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-06-02T10:00:00.000Z" }
HTTP 201
[Captures]
q1: jsonpath "$.id"

POST {{host}}/users/v{{run}}_priv/posts
{ "text": "priv two #v{{run}} #w{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-06-03T10:00:00.000Z" }
HTTP 201
[Captures]
q2: jsonpath "$.id"

POST {{host}}/users/v{{run}}_blk/posts
{ "text": "blk #v{{run}}", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2024-06-04T10:00:00.000Z" }
HTTP 201
[Captures]
b1: jsonpath "$.id"

POST {{host}}/users/v{{run}}_priv/followers
X-Viewer: v{{run}}_fol
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

POST {{host}}/users/v{{run}}_priv/follow-requests/v{{run}}_fol/approve
X-Viewer: v{{run}}_priv
HTTP 200

# pend has only requested: that opens nothing
POST {{host}}/users/v{{run}}_priv/followers
X-Viewer: v{{run}}_pend
HTTP 202
[Asserts]
jsonpath "$.status" == "requested"

# pub blocks blk
PUT {{host}}/users/v{{run}}_pub/blocks/v{{run}}_blk
X-Viewer: v{{run}}_pub
HTTP 204

# ── a single post of a private account ──
GET {{host}}/posts/{{q1}}
HTTP 404

GET {{host}}/posts/{{q1}}
X-Viewer: v{{run}}_out
HTTP 404

GET {{host}}/posts/{{q1}}
X-Viewer: v{{run}}_pend
HTTP 404

GET {{host}}/posts/{{q1}}
X-Viewer: v{{run}}_fol
HTTP 200

GET {{host}}/posts/{{q1}}
X-Viewer: v{{run}}_priv
HTTP 200

# ── the author feed and stats: 403 private, not 404 ──
GET {{host}}/users/v{{run}}_priv/posts
HTTP 403
[Asserts]
jsonpath "$.error.code" == "private"

GET {{host}}/users/v{{run}}_priv/posts
X-Viewer: v{{run}}_out
HTTP 403

GET {{host}}/users/v{{run}}_priv/posts
X-Viewer: v{{run}}_pend
HTTP 403

GET {{host}}/users/v{{run}}_priv/posts
X-Viewer: v{{run}}_fol
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{q2}}"
jsonpath "$.items[1].id" == "{{q1}}"

GET {{host}}/users/v{{run}}_priv/posts
X-Viewer: v{{run}}_priv
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{q2}}"
jsonpath "$.items[1].id" == "{{q1}}"

GET {{host}}/users/v{{run}}_priv/stats
[Query]
from: 2024-06-01
to: 2024-06-30
HTTP 403

GET {{host}}/users/v{{run}}_priv/stats
X-Viewer: v{{run}}_fol
[Query]
from: 2024-06-01
to: 2024-06-30
HTTP 200
[Asserts]
jsonpath "$.posts" == 2

GET {{host}}/users/v{{run}}_priv/stats
X-Viewer: v{{run}}_out
[Query]
from: 2024-06-01
to: 2024-06-30
HTTP 403

GET {{host}}/users/v{{run}}_priv/stats
X-Viewer: v{{run}}_pend
[Query]
from: 2024-06-01
to: 2024-06-30
HTTP 403

# pub blocked blk: for blk, pub is hidden (404); for pub, blk exists but shows nothing (200, empty)
GET {{host}}/users/v{{run}}_pub/stats
X-Viewer: v{{run}}_blk
[Query]
from: 2024-06-01
to: 2024-06-30
HTTP 404

GET {{host}}/users/v{{run}}_pub/posts
X-Viewer: v{{run}}_blk
HTTP 404

GET {{host}}/users/v{{run}}_blk/posts
X-Viewer: v{{run}}_pub
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{host}}/users/v{{run}}_blk/stats
X-Viewer: v{{run}}_pub
[Query]
from: 2024-06-01
to: 2024-06-30
HTTP 200
[Asserts]
jsonpath "$.posts" == 0

# ── the hashtag feed depends on the viewer ──
GET {{host}}/hashtags/v{{run}}/posts
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{p1}}"

# hidden posts between pages must not shorten a page or end the feed early
GET {{host}}/hashtags/v{{run}}/posts
[Query]
limit: 1
HTTP 200
[Captures]
h1: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items[0].id" == "{{b1}}"

GET {{host}}/hashtags/v{{run}}/posts
[Query]
limit: 1
cursor: {{h1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{p1}}"

GET {{host}}/hashtags/v{{run}}/posts
X-Viewer: v{{run}}_fol
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{q2}}"
jsonpath "$.items[2].id" == "{{q1}}"
jsonpath "$.items[3].id" == "{{p1}}"

GET {{host}}/hashtags/v{{run}}/posts
X-Viewer: v{{run}}_pend
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{p1}}"

# blocks hide posts in both directions: pub blocked blk
GET {{host}}/hashtags/v{{run}}/posts
X-Viewer: v{{run}}_pub
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{p1}}"

GET {{host}}/hashtags/v{{run}}/posts
X-Viewer: v{{run}}_blk
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{b1}}"

GET {{host}}/posts/{{p1}}
X-Viewer: v{{run}}_blk
HTTP 404

GET {{host}}/posts/{{b1}}
X-Viewer: v{{run}}_pub
HTTP 404

# ── search and digest follow the same rule ──
GET {{host}}/posts
[Query]
tags: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{p1}}"

GET {{host}}/posts
X-Viewer: v{{run}}_fol
[Query]
tags: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{q2}}"
jsonpath "$.items[2].id" == "{{q1}}"
jsonpath "$.items[3].id" == "{{p1}}"

GET {{host}}/posts
X-Viewer: v{{run}}_pub
[Query]
tags: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{p1}}"

GET {{host}}/posts
X-Viewer: v{{run}}_pend
[Query]
tags: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{p1}}"

GET {{host}}/posts
X-Viewer: v{{run}}_blk
[Query]
tags: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].id" == "{{b1}}"

GET {{host}}/hashtag-digest
[Query]
tags: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items[0].posts" count == 2
jsonpath "$.items[0].posts[0].id" == "{{b1}}"
jsonpath "$.items[0].posts[1].id" == "{{p1}}"

GET {{host}}/hashtag-digest
X-Viewer: v{{run}}_pub
[Query]
tags: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items[0].posts" count == 1
jsonpath "$.items[0].posts[0].id" == "{{p1}}"

GET {{host}}/hashtag-digest
X-Viewer: v{{run}}_fol
[Query]
tags: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items[0].posts" count == 3
jsonpath "$.items[0].posts[1].id" == "{{q2}}"
jsonpath "$.items[0].post_count" == 2

# ── counters: public authors only, the same for every viewer ──
GET {{host}}/hashtags/v{{run}}
HTTP 200
[Asserts]
jsonpath "$.post_count" == 2
jsonpath "$.last_post_at" == "2024-06-04T10:00:00.000Z"

GET {{host}}/hashtags/v{{run}}
X-Viewer: v{{run}}_fol
HTTP 200
[Asserts]
jsonpath "$.post_count" == 2
jsonpath "$.last_post_at" == "2024-06-04T10:00:00.000Z"

GET {{host}}/hashtags/v{{run}}
X-Viewer: v{{run}}_pub
HTTP 200
[Asserts]
jsonpath "$.post_count" == 2
jsonpath "$.last_post_at" == "2024-06-04T10:00:00.000Z"

GET {{host}}/hashtags
X-Viewer: v{{run}}_fol
[Query]
prefix: v{{run}}
HTTP 200
[Asserts]
jsonpath "$.items[0].post_count" == 2

# the newest post with this tag is private: last_post_at ignores it
GET {{host}}/hashtags/w{{run}}
X-Viewer: v{{run}}_fol
HTTP 200
[Asserts]
jsonpath "$.post_count" == 1
jsonpath "$.last_post_at" == "2024-06-01T10:00:00.000Z"

# a tag only private authors use does not exist, even for their followers
# related tags too: q2 (private) shares TAG and TAG2, q1 (private) TAG and TAG3; only p1 counts
GET {{host}}/hashtags/v{{run}}/related
X-Viewer: v{{run}}_fol
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].tag" == "w{{run}}"
jsonpath "$.items[0].posts" == 1

GET {{host}}/hashtags/x{{run}}
X-Viewer: v{{run}}_fol
HTTP 404

GET {{host}}/hashtags
X-Viewer: v{{run}}_fol
[Query]
prefix: x{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# ── a follow ends, the content closes ──
DELETE {{host}}/users/v{{run}}_priv/followers/v{{run}}_fol
X-Viewer: v{{run}}_fol
HTTP 204

GET {{host}}/posts/{{q1}}
X-Viewer: v{{run}}_fol
HTTP 404

GET {{host}}/hashtags/v{{run}}/posts
X-Viewer: v{{run}}_fol
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].id" == "{{b1}}"
jsonpath "$.items[1].id" == "{{p1}}"

# ── the account goes public ──
PATCH {{host}}/users/v{{run}}_priv
{ "is_private": false }
HTTP 200

GET {{host}}/posts/{{q1}}
HTTP 200

GET {{host}}/hashtags/v{{run}}
HTTP 200
[Asserts]
jsonpath "$.post_count" == 4

