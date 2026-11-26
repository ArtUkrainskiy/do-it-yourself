# The interest tree: creation, depth limit, moving a subtree, cycles, deletion.
# Slugs are unique per run (t{{run}}...).

POST {{host}}/interests
{ "slug": "t{{run}}", "name": "T root" }
HTTP 201
[Asserts]
jsonpath "$.parent" == null
jsonpath "$.path" count == 1
jsonpath "$.children" count == 0

POST {{host}}/interests
{ "slug": "t{{run}}-a", "name": "T a", "parent": "t{{run}}" }
HTTP 201
[Asserts]
jsonpath "$.parent" == "t{{run}}"

POST {{host}}/interests
{ "slug": "t{{run}}-b", "name": "T b", "parent": "t{{run}}-a" }
HTTP 201
[Asserts]
jsonpath "$.path" count == 3
jsonpath "$.path[0]" == "t{{run}}"
jsonpath "$.path[1]" == "t{{run}}-a"
jsonpath "$.path[2]" == "t{{run}}-b"

# depth 4 is not allowed
POST {{host}}/interests
{ "slug": "t{{run}}-c", "name": "T c", "parent": "t{{run}}-b" }
HTTP 422
[Asserts]
jsonpath "$.error.code" == "validation"
jsonpath "$.error.fields.parent" exists

# duplicate slug
POST {{host}}/interests
{ "slug": "t{{run}}-a", "name": "dup" }
HTTP 409
[Asserts]
jsonpath "$.error.code" == "conflict"
jsonpath "$.error.fields.slug" exists

# non-existent parent
POST {{host}}/interests
{ "slug": "t{{run}}-orphan", "name": "orphan", "parent": "no-such-{{run}}" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.parent" exists

# invalid slug
POST {{host}}/interests
{ "slug": "Bad Slug", "name": "bad" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.slug" exists

# children are sorted by name: "A child" comes before "T a"
POST {{host}}/interests
{ "slug": "t{{run}}-z", "name": "A child", "parent": "t{{run}}" }
HTTP 201

GET {{host}}/interests/t{{run}}
HTTP 200
[Asserts]
jsonpath "$.children" count == 2
jsonpath "$.children[0].slug" == "t{{run}}-z"
jsonpath "$.children[1].slug" == "t{{run}}-a"

# the tree as a whole
GET {{host}}/interests
HTTP 200
[Asserts]
jsonpath "$.items[*].slug" contains "t{{run}}"
jsonpath "$.items[*].slug" contains "art"
jsonpath "$.items[?(@.slug=='art')].children[*].slug" contains "photo"
jsonpath "$.items[?(@.slug=='art')].children[?(@.slug=='photo')].children[*].slug" contains "street-photo"

# cycle: moving the root under its own grandchild
PATCH {{host}}/interests/t{{run}}
{ "parent": "t{{run}}-b" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.parent" exists

# moving under itself
PATCH {{host}}/interests/t{{run}}-a
{ "parent": "t{{run}}-a" }
HTTP 422

# the same for a root leaf: here the depth check does not save you
# (1 level + 1 = 2 ≤ 3), only an explicit cycle check does
POST {{host}}/interests
{ "slug": "t{{run}}-solo", "name": "T solo" }
HTTP 201

PATCH {{host}}/interests/t{{run}}-solo
{ "parent": "t{{run}}-solo" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.parent" exists

GET {{host}}/interests/t{{run}}-solo
HTTP 200
[Asserts]
jsonpath "$.parent" == null

DELETE {{host}}/interests/t{{run}}-solo
HTTP 204

# second tree: r2 → x
POST {{host}}/interests
{ "slug": "t{{run}}-r2", "name": "T r2" }
HTTP 201

POST {{host}}/interests
{ "slug": "t{{run}}-x", "name": "T x", "parent": "t{{run}}-r2" }
HTTP 201

# a (with child b) under x: b would end up at depth 4 → not allowed
PATCH {{host}}/interests/t{{run}}-a
{ "parent": "t{{run}}-x" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.parent" exists

# a under r2 is fine; the descendant's path must be updated too
PATCH {{host}}/interests/t{{run}}-a
{ "parent": "t{{run}}-r2", "name": "T a moved" }
HTTP 200
[Asserts]
jsonpath "$.name" == "T a moved"
jsonpath "$.parent" == "t{{run}}-r2"

GET {{host}}/interests/t{{run}}-b
HTTP 200
[Asserts]
jsonpath "$.path" count == 3
jsonpath "$.path[0]" == "t{{run}}-r2"
jsonpath "$.path[1]" == "t{{run}}-a"

# into the root
PATCH {{host}}/interests/t{{run}}-a
{ "parent": null }
HTTP 200
[Asserts]
jsonpath "$.parent" == null

GET {{host}}/interests/t{{run}}-b
HTTP 200
[Asserts]
jsonpath "$.path" count == 2
jsonpath "$.path[0]" == "t{{run}}-a"

GET {{host}}/interests/t{{run}}-r2
HTTP 200
[Asserts]
jsonpath "$.children" count == 1

# a node with children cannot be deleted
DELETE {{host}}/interests/t{{run}}-a
HTTP 409
[Asserts]
jsonpath "$.error.code" == "has_children"

DELETE {{host}}/interests/t{{run}}-b
HTTP 204

DELETE {{host}}/interests/t{{run}}-a
HTTP 204

GET {{host}}/interests/t{{run}}-a
HTTP 404

PATCH {{host}}/interests/t{{run}}-a
{ "name": "ghost" }
HTTP 404

# clean-up
DELETE {{host}}/interests/t{{run}}-x
HTTP 204

DELETE {{host}}/interests/t{{run}}-r2
HTTP 204

DELETE {{host}}/interests/t{{run}}-z
HTTP 204

DELETE {{host}}/interests/t{{run}}
HTTP 204
