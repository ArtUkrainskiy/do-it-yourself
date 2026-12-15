# Registration: response shape, case-insensitive uniqueness, validation.

POST {{host}}/users
{
  "username": "Alice_{{run}}",
  "email": "Alice_{{run}}@Example.COM",
  "password": "correct horse battery",
  "display_name": "Alice",
  "bio": "film photography and coffee",
  "birth_date": "1995-04-12",
  "country": "de",
  "languages": ["fr", "en", "de"],
  "interests": ["street-photo", "coffee", "art"]
}
HTTP 201
[Captures]
alice_id: jsonpath "$.id"
[Asserts]
jsonpath "$.id" matches /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/
jsonpath "$.username" == "Alice_{{run}}"
jsonpath "$.email" == "alice_{{run}}@example.com"
jsonpath "$.display_name" == "Alice"
jsonpath "$.birth_date" == "1995-04-12"
jsonpath "$.country.code" == "DE"
jsonpath "$.country.name" == "Germany"
# the client's order is preserved
jsonpath "$.languages" count == 3
jsonpath "$.languages[0].code" == "fr"
jsonpath "$.languages[1].code" == "en"
jsonpath "$.languages[2].code" == "de"
jsonpath "$.languages[0].name" == "French"
# sorted by slug
jsonpath "$.interests" count == 3
jsonpath "$.interests[0].slug" == "art"
jsonpath "$.interests[1].slug" == "coffee"
jsonpath "$.interests[2].slug" == "street-photo"
jsonpath "$.interests[2].name" == "Street photography"
jsonpath "$.password" not exists
jsonpath "$.password_hash" not exists
jsonpath "$.created_at" matches /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/
jsonpath "$.updated_at" matches /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/
jsonpath "$.updated_at" exists

# lookup is case-insensitive, the display form is preserved
GET {{host}}/users/ALICE_{{run}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{alice_id}}"
jsonpath "$.username" == "Alice_{{run}}"
jsonpath "$.languages[0].code" == "fr"
jsonpath "$.password" not exists

# minimal registration: optional fields come back as null / []
POST {{host}}/users
{
  "username": "bob_{{run}}",
  "email": "bob_{{run}}@example.com",
  "password": "12345678",
  "display_name": "Bob"
}
HTTP 201
[Asserts]
jsonpath "$.bio" == null
jsonpath "$.birth_date" == null
jsonpath "$.country" == null
jsonpath "$.languages" count == 0
jsonpath "$.interests" count == 0

# ── uniqueness ─────────────────────────────────────────────

# username differs only in case
POST {{host}}/users
{
  "username": "alice_{{run}}",
  "email": "other_{{run}}@example.com",
  "password": "12345678",
  "display_name": "Fake Alice"
}
HTTP 409
[Asserts]
jsonpath "$.error.code" == "conflict"
jsonpath "$.error.fields.username" exists
jsonpath "$.error.fields.email" not exists

# an invalid request is a 422 even if the username is taken
POST {{host}}/users
{ "username": "alice_{{run}}", "email": "w1_{{run}}@example.com", "password": "short", "display_name": "V" }
HTTP 422
[Asserts]
jsonpath "$.error.code" == "validation"
jsonpath "$.error.fields.password" exists

# email differs only in case
POST {{host}}/users
{
  "username": "carol_{{run}}",
  "email": "ALICE_{{run}}@example.com",
  "password": "12345678",
  "display_name": "Carol"
}
HTTP 409
[Asserts]
jsonpath "$.error.fields.email" exists
jsonpath "$.error.fields.username" not exists

# both are taken — both are reported
POST {{host}}/users
{
  "username": "BOB_{{run}}",
  "email": "Bob_{{run}}@example.com",
  "password": "12345678",
  "display_name": "Bob 2"
}
HTTP 409
[Asserts]
jsonpath "$.error.fields.username" exists
jsonpath "$.error.fields.email" exists

# ── validation ─────────────────────────────────────────────

POST {{host}}/users
{ "username": "ab", "email": "v1_{{run}}@example.com", "password": "12345678", "display_name": "V" }
HTTP 422
[Asserts]
jsonpath "$.error.code" == "validation"
jsonpath "$.error.fields.username" exists

POST {{host}}/users
{ "username": "bad-name_{{run}}", "email": "v2_{{run}}@example.com", "password": "12345678", "display_name": "V" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.username" exists

POST {{host}}/users
{ "username": "v3_{{run}}", "email": "not-an-email", "password": "12345678", "display_name": "V" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.email" exists

POST {{host}}/users
{ "username": "v4_{{run}}", "email": "v4_{{run}}@example.com", "password": "short", "display_name": "V" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.password" exists

POST {{host}}/users
{ "username": "v5_{{run}}", "email": "v5_{{run}}@example.com", "password": "12345678" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.display_name" exists

# younger than 13
POST {{host}}/users
{ "username": "v6_{{run}}", "email": "v6_{{run}}@example.com", "password": "12345678", "display_name": "V", "birth_date": "2025-01-01" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.birth_date" exists

# in the future
POST {{host}}/users
{ "username": "v7_{{run}}", "email": "v7_{{run}}@example.com", "password": "12345678", "display_name": "V", "birth_date": "2999-01-01" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.birth_date" exists

# not a date
POST {{host}}/users
{ "username": "v8_{{run}}", "email": "v8_{{run}}@example.com", "password": "12345678", "display_name": "V", "birth_date": "1990-02-30" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.birth_date" exists

# non-existent country
POST {{host}}/users
{ "username": "v9_{{run}}", "email": "v9_{{run}}@example.com", "password": "12345678", "display_name": "V", "country": "QX" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.country" exists

# non-existent language
POST {{host}}/users
{ "username": "v10_{{run}}", "email": "v10_{{run}}@example.com", "password": "12345678", "display_name": "V", "languages": ["en", "xx"] }
HTTP 422
[Asserts]
jsonpath "$.error.fields.languages" exists

# duplicates in languages
POST {{host}}/users
{ "username": "v11_{{run}}", "email": "v11_{{run}}@example.com", "password": "12345678", "display_name": "V", "languages": ["en", "EN"] }
HTTP 422
[Asserts]
jsonpath "$.error.fields.languages" exists

# more than 5 languages
POST {{host}}/users
{ "username": "v12_{{run}}", "email": "v12_{{run}}@example.com", "password": "12345678", "display_name": "V", "languages": ["en", "de", "fr", "es", "it", "pt"] }
HTTP 422
[Asserts]
jsonpath "$.error.fields.languages" exists

# non-existent interest
POST {{host}}/users
{ "username": "v13_{{run}}", "email": "v13_{{run}}@example.com", "password": "12345678", "display_name": "V", "interests": ["coffee", "no-such-{{run}}"] }
HTTP 422
[Asserts]
jsonpath "$.error.fields.interests" exists

# the length of a password is in characters: 72 Cyrillic letters are 144 bytes, and still valid
POST {{host}}/users
{ "username": "v14_{{run}}", "email": "v14_{{run}}@example.com", "password": "жжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжж", "display_name": "V" }
HTTP 201

POST {{host}}/users
{ "username": "v15_{{run}}", "email": "v15_{{run}}@example.com", "password": "жжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжж", "display_name": "V" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.password" exists

# none of the rejected registrations was half-created
GET {{host}}/users/v10_{{run}}
HTTP 404

GET {{host}}/users/v13_{{run}}
HTTP 404

GET {{host}}/users/nobody_{{run}}
HTTP 404
[Asserts]
jsonpath "$.error.code" == "not_found"
