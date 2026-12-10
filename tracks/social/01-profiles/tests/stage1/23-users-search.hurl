# People search: filters, interest subtree, username prefix, cursor pagination.
# Test data is isolated by a unique interest s{{run}}.

POST {{host}}/interests
{ "slug": "s{{run}}", "name": "S root" }
HTTP 201

POST {{host}}/interests
{ "slug": "s{{run}}-c", "name": "S child", "parent": "s{{run}}" }
HTTP 201

# registered in this order: one → two → three (results are newest first; the delay keeps created_at apart)
POST {{host}}/users
{ "username": "s{{run}}_one", "email": "s1_{{run}}@example.com", "password": "12345678", "display_name": "One",
  "country": "DE", "languages": ["en"], "interests": ["s{{run}}-c"] }
HTTP 201
[Captures]
one_id: jsonpath "$.id"

POST {{host}}/users
[Options]
delay: 5
{ "username": "s{{run}}_two", "email": "s2_{{run}}@example.com", "password": "12345678", "display_name": "Two",
  "country": "FR", "interests": ["s{{run}}"] }
HTTP 201

POST {{host}}/users
[Options]
delay: 5
{ "username": "S{{run}}_Three", "email": "s3_{{run}}@example.com", "password": "12345678", "display_name": "Three",
  "country": "DE", "languages": ["de", "en"], "interests": ["s{{run}}-c", "s{{run}}", "coffee"] }
HTTP 201

# deleted — must not appear in search
POST {{host}}/users
{ "username": "s{{run}}_gone", "email": "s4_{{run}}@example.com", "password": "12345678", "display_name": "Gone",
  "country": "DE", "interests": ["s{{run}}-c"] }
HTTP 201

DELETE {{host}}/users/s{{run}}_gone
HTTP 200

# the interest includes its subtree; Three has both s and s-c and is listed once
GET {{host}}/users?interest=s{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 3
jsonpath "$.items[0].username" == "S{{run}}_Three"
jsonpath "$.items[1].username" == "s{{run}}_two"
jsonpath "$.items[2].username" == "s{{run}}_one"
jsonpath "$.items[2].id" == "{{one_id}}"
jsonpath "$.items[2].display_name" == "One"
jsonpath "$.items[2].country" == "DE"
jsonpath "$.next_cursor" == null

GET {{host}}/users?interest=s{{run}}-c
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "S{{run}}_Three"
jsonpath "$.items[1].username" == "s{{run}}_one"

# filters combine with AND, codes are case-insensitive
GET {{host}}/users?interest=s{{run}}&country=de
HTTP 200
[Asserts]
jsonpath "$.items" count == 2

GET {{host}}/users?interest=s{{run}}&country=DE&language=DE
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "S{{run}}_Three"

# a language at any position, not only the first one
GET {{host}}/users?interest=s{{run}}&language=en
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "S{{run}}_Three"
jsonpath "$.items[1].username" == "s{{run}}_one"

# a full last page has no next_cursor
GET {{host}}/users?interest=s{{run}}-c&limit=2
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.next_cursor" == null

# username prefix, case-insensitive
GET {{host}}/users?q=S{{run}}_T
HTTP 200
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "S{{run}}_Three"
jsonpath "$.items[1].username" == "s{{run}}_two"

# q is a literal string: `_` and `%` are not wildcards.
# s{{run}}x_extra must not match the prefix "s{{run}}_".
POST {{host}}/users
{ "username": "s{{run}}x_extra", "email": "s6_{{run}}@example.com", "password": "12345678", "display_name": "Extra",
  "country": "FR" }
HTTP 201

GET {{host}}/users?q=s{{run}}_&country=FR
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "s{{run}}_two"

GET {{host}}/users
[Query]
q: %{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# nor is the LIKE escape character: "s…\_" must not become "s…_" (default escape in PG and MySQL)
GET {{host}}/users
[Query]
q: s{{run}}\\_
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# and not a regular expression either (a trap for Mongo `$regex`): `.` is an ordinary character
GET {{host}}/users
[Query]
q: s{{run}}.
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# unknown filter values — an empty list, not an error
GET {{host}}/users?interest=s{{run}}&country=QX
HTTP 200
[Asserts]
jsonpath "$.items" count == 0
jsonpath "$.next_cursor" == null

GET {{host}}/users?interest=no-such-{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

# pagination
GET {{host}}/users?interest=s{{run}}&limit=2
HTTP 200
[Captures]
cursor: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[0].username" == "S{{run}}_Three"
jsonpath "$.items[1].username" == "s{{run}}_two"
jsonpath "$.next_cursor" isString

GET {{host}}/users
[Query]
interest: s{{run}}
limit: 2
cursor: {{cursor}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "s{{run}}_one"
jsonpath "$.next_cursor" == null

# a new user does not shift a page that is already being read:
# the cursor points at a position, not an offset
POST {{host}}/users
{ "username": "s{{run}}_late", "email": "s5_{{run}}@example.com", "password": "12345678", "display_name": "Late",
  "interests": ["s{{run}}"] }
HTTP 201

GET {{host}}/users
[Query]
interest: s{{run}}
limit: 2
cursor: {{cursor}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].username" == "s{{run}}_one"

# default limit is 20 (on a fresh DB there may be fewer users)
GET {{host}}/users
HTTP 200
[Asserts]
jsonpath "$.items" count <= 20

# invalid parameters
GET {{host}}/users?limit=0
HTTP 422
[Asserts]
jsonpath "$.error.fields.limit" exists

GET {{host}}/users?limit=101
HTTP 422

GET {{host}}/users?limit=abc
HTTP 422

GET {{host}}/users?cursor=definitely-not-a-cursor
HTTP 422
[Asserts]
jsonpath "$.error.fields.cursor" exists
