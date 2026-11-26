# Countries: upsert, code normalisation, validation, delete.
# QZ is from the user-assigned ISO range, so it never clashes with real data.

# clean up after a possibly failed previous run
DELETE {{host}}/countries/QZ
HTTP *

# creation: lower-case code is normalised
PUT {{host}}/countries/qz
{
  "name": "Testland",
  "phone_code": "+999"
}
HTTP 201
[Asserts]
jsonpath "$.code" == "QZ"
jsonpath "$.name" == "Testland"
jsonpath "$.phone_code" == "+999"

# repeated PUT is a full replace: 200 and phone_code is reset
PUT {{host}}/countries/QZ
{
  "name": "Testland Republic"
}
HTTP 200
[Asserts]
jsonpath "$.name" == "Testland Republic"
jsonpath "$.phone_code" == null

GET {{host}}/countries/qZ
HTTP 200
[Asserts]
jsonpath "$.code" == "QZ"

# list is sorted by name
GET {{host}}/countries
HTTP 200
[Asserts]
jsonpath "$.items[*].code" contains "QZ"
jsonpath "$.items[*].code" contains "RU"
jsonpath "$.items[0].name" == "Antarctica"

# validation
PUT {{host}}/countries/Q1
{
  "name": "Bad"
}
HTTP 422
[Asserts]
jsonpath "$.error.code" == "validation"
jsonpath "$.error.fields.code" exists

PUT {{host}}/countries/QZ
{
  "phone_code": "+1"
}
HTTP 422
[Asserts]
jsonpath "$.error.fields.name" exists

PUT {{host}}/countries/QZ
{
  "name": "Testland",
  "phone_code": "999"
}
HTTP 422
[Asserts]
jsonpath "$.error.fields.phone_code" exists

# deletion
DELETE {{host}}/countries/QZ
HTTP 204

GET {{host}}/countries/QZ
HTTP 404
[Asserts]
jsonpath "$.error.code" == "not_found"

DELETE {{host}}/countries/QZ
HTTP 404
