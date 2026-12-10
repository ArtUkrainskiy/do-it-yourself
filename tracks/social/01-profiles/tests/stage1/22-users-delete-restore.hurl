# Deletion with restore: username/email are freed immediately,
# reference data that a restorable user points to cannot be deleted.

# a dedicated country, language and interest, to check in_use. QY and qy are shared between runs (earlier
# runs' users may hold them too); only the per-run interest d{{run}} proves that a deleted user locks it.
PUT {{host}}/countries/QY
{ "name": "Delete-test land" }
HTTP *

PUT {{host}}/languages/qy
{ "name": "Zz delete-test tongue" }
HTTP *

POST {{host}}/interests
{ "slug": "d{{run}}", "name": "D interest" }
HTTP 201

POST {{host}}/users
{
  "username": "Frank_{{run}}",
  "email": "frank_{{run}}@example.com",
  "password": "12345678",
  "display_name": "Frank",
  "country": "QY",
  "languages": ["en", "qy"],
  "interests": ["d{{run}}"]
}
HTTP 201
[Captures]
frank_id: jsonpath "$.id"

# reference data in use cannot be deleted
DELETE {{host}}/countries/QY
HTTP 409
[Asserts]
jsonpath "$.error.code" == "in_use"

DELETE {{host}}/interests/d{{run}}
HTTP 409
[Asserts]
jsonpath "$.error.code" == "in_use"

DELETE {{host}}/languages/qy
HTTP 409
[Asserts]
jsonpath "$.error.code" == "in_use"

# deletion
DELETE {{host}}/users/frank_{{run}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{frank_id}}"
jsonpath "$.username" == "Frank_{{run}}"
jsonpath "$.deleted_at" exists
jsonpath "$.restore_until" toDate "%+" daysAfterNow >= 29

GET {{host}}/users/Frank_{{run}}
HTTP 404

DELETE {{host}}/users/frank_{{run}}
HTTP 404

# the deleted user can still be restored, so the reference data stays locked
DELETE {{host}}/interests/d{{run}}
HTTP 409
[Asserts]
jsonpath "$.error.code" == "in_use"

DELETE {{host}}/countries/QY
HTTP 409
[Asserts]
jsonpath "$.error.code" == "in_use"

# username and email are free: someone else takes them (with a different case)
POST {{host}}/users
{ "username": "FRANK_{{run}}", "email": "FRANK_{{run}}@example.com", "password": "12345678", "display_name": "New Frank" }
HTTP 201
[Captures]
new_frank_id: jsonpath "$.id"
[Asserts]
jsonpath "$.id" != "{{frank_id}}"

# restore is impossible: both fields are taken
POST {{host}}/users/deleted/{{frank_id}}/restore
HTTP 409
[Asserts]
jsonpath "$.error.code" == "conflict"
jsonpath "$.error.fields.username" exists
jsonpath "$.error.fields.email" exists

# the new Frank was not touched by the failed restore
GET {{host}}/users/frank_{{run}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{new_frank_id}}"
jsonpath "$.display_name" == "New Frank"

# the new Frank leaves — now the old one can be restored
DELETE {{host}}/users/frank_{{run}}
HTTP 200

POST {{host}}/users/deleted/{{frank_id}}/restore
HTTP 200
[Asserts]
jsonpath "$.id" == "{{frank_id}}"
jsonpath "$.username" == "Frank_{{run}}"
jsonpath "$.display_name" == "Frank"
jsonpath "$.country.code" == "QY"
jsonpath "$.languages[0].code" == "en"
jsonpath "$.interests[0].slug" == "d{{run}}"

# names come from the reference data as it is now
PUT {{host}}/countries/QY
{ "name": "Renamed land {{run}}" }
HTTP 200

PATCH {{host}}/interests/d{{run}}
{ "name": "Renamed interest {{run}}" }
HTTP 200

GET {{host}}/users/frank_{{run}}
HTTP 200
[Asserts]
jsonpath "$.country.name" == "Renamed land {{run}}"
jsonpath "$.interests[0].name" == "Renamed interest {{run}}"

GET {{host}}/users/frank_{{run}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{frank_id}}"

# a second restore: the user is not deleted
POST {{host}}/users/deleted/{{frank_id}}/restore
HTTP 404

# the new Frank cannot be restored either: his username is taken by the old one
POST {{host}}/users/deleted/{{new_frank_id}}/restore
HTTP 409

# garbage instead of an id
POST {{host}}/users/deleted/not-a-real-id/restore
HTTP 404

POST {{host}}/users/deleted/00000000-0000-0000-0000-000000000000/restore
HTTP 404
