# Countries and languages: upsert with a normalised code, read, sorted lists.
# QZ / zz never clash with real data (QZ is from the user-assigned ISO range). Nothing deletes them: the first PUT
# answers 201 on the first run and 200 later.

PUT {{host}}/countries/qz
{ "name": "Testland", "phone_code": "+999" }
HTTP *
[Asserts]
status < 300
jsonpath "$.code" == "QZ"
jsonpath "$.name" == "Testland"
jsonpath "$.phone_code" == "+999"

# a repeated PUT is a full replace: 200, and phone_code is reset
PUT {{host}}/countries/QZ
{ "name": "Testland Republic" }
HTTP 200
[Asserts]
jsonpath "$.name" == "Testland Republic"
jsonpath "$.phone_code" == null

GET {{host}}/countries/qZ
HTTP 200
[Asserts]
jsonpath "$.code" == "QZ"
jsonpath "$.name" == "Testland Republic"

GET {{host}}/countries/QX
HTTP 404
[Asserts]
jsonpath "$.error.code" == "not_found"

# the list is sorted by name
GET {{host}}/countries
HTTP 200
[Asserts]
jsonpath "$.items[*].code" contains "QZ"
jsonpath "$.items[*].code" contains "RU"
jsonpath "$.items[0].name" == "Antarctica"

PUT {{host}}/countries/Q1
{ "name": "Bad" }
HTTP 422
[Asserts]
jsonpath "$.error.code" == "validation"
jsonpath "$.error.fields.code" exists

# languages: the same, but the code is lower case
PUT {{host}}/languages/ZZ
{ "name": "Testish", "native_name": "Тестский" }
HTTP *
[Asserts]
status < 300
jsonpath "$.code" == "zz"
jsonpath "$.native_name" == "Тестский"

GET {{host}}/languages/zz
HTTP 200

GET {{host}}/languages
HTTP 200
[Asserts]
jsonpath "$.items[*].code" contains "zz"
jsonpath "$.items[0].name" == "Arabic"
jsonpath "$.items[6].name" == "Esperanto"
