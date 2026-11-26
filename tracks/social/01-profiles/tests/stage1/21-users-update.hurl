# Partial update: null clears optional fields, sets are replaced, renaming.

POST {{host}}/users
{
  "username": "dora_{{run}}",
  "email": "dora_{{run}}@example.com",
  "password": "12345678",
  "display_name": "Dora",
  "bio": "hello",
  "birth_date": "1990-01-01",
  "country": "FR",
  "languages": ["fr"],
  "interests": ["yoga"]
}
HTTP 201
[Captures]
dora_id: jsonpath "$.id"
dora_updated: jsonpath "$.updated_at"

POST {{host}}/users
{ "username": "eve_{{run}}", "email": "eve_{{run}}@example.com", "password": "12345678", "display_name": "Eve" }
HTTP 201

# only display_name changes, the rest is untouched
PATCH {{host}}/users/dora_{{run}}
{ "display_name": "Dora the Explorer" }
HTTP 200
[Asserts]
jsonpath "$.display_name" == "Dora the Explorer"
jsonpath "$.bio" == "hello"
jsonpath "$.country.code" == "FR"
jsonpath "$.languages[0].code" == "fr"
jsonpath "$.updated_at" != "{{dora_updated}}"

# null clears, arrays are replaced wholesale
PATCH {{host}}/users/DORA_{{run}}
{
  "bio": null,
  "country": null,
  "languages": ["es", "fr"],
  "interests": []
}
HTTP 200
[Asserts]
jsonpath "$.bio" == null
jsonpath "$.country" == null
jsonpath "$.birth_date" == "1990-01-01"
jsonpath "$.languages" count == 2
jsonpath "$.languages[0].code" == "es"
jsonpath "$.languages[1].code" == "fr"
jsonpath "$.interests" count == 0

# the changes are persisted
GET {{host}}/users/dora_{{run}}
HTTP 200
[Asserts]
jsonpath "$.languages[0].code" == "es"
jsonpath "$.interests" count == 0
jsonpath "$.country" == null

# null for a required field
PATCH {{host}}/users/dora_{{run}}
{ "display_name": null }
HTTP 422
[Asserts]
jsonpath "$.error.fields.display_name" exists

# validation on PATCH, and nothing is applied
PATCH {{host}}/users/dora_{{run}}
{ "display_name": "Should not apply", "languages": ["xx"] }
HTTP 422
[Asserts]
jsonpath "$.error.fields.languages" exists

GET {{host}}/users/dora_{{run}}
HTTP 200
[Asserts]
jsonpath "$.display_name" == "Dora the Explorer"

# renaming to someone else's username (different case)
PATCH {{host}}/users/dora_{{run}}
{ "username": "EVE_{{run}}" }
HTTP 409
[Asserts]
jsonpath "$.error.fields.username" exists

# someone else's email
PATCH {{host}}/users/dora_{{run}}
{ "email": "Eve_{{run}}@example.com" }
HTTP 409
[Asserts]
jsonpath "$.error.fields.email" exists

# changing the case of your own username is not a conflict
PATCH {{host}}/users/dora_{{run}}
{ "username": "Dora_{{run}}" }
HTTP 200
[Asserts]
jsonpath "$.username" == "Dora_{{run}}"

# real rename
PATCH {{host}}/users/dora_{{run}}
{ "username": "dora_new_{{run}}", "email": "Dora.New_{{run}}@example.com" }
HTTP 200
[Asserts]
jsonpath "$.id" == "{{dora_id}}"
jsonpath "$.username" == "dora_new_{{run}}"
jsonpath "$.email" == "dora.new_{{run}}@example.com"

GET {{host}}/users/dora_{{run}}
HTTP 404

GET {{host}}/users/dora_new_{{run}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{dora_id}}"

# the old username is free again
POST {{host}}/users
{ "username": "dora_{{run}}", "email": "dora_{{run}}@example.com", "password": "12345678", "display_name": "Another Dora" }
HTTP 201

PATCH {{host}}/users/nobody_{{run}}
{ "display_name": "x" }
HTTP 404
