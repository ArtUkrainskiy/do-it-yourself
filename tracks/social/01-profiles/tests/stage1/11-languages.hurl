# Languages: same as countries, but the code is lower case.

DELETE {{host}}/languages/zz
HTTP *

PUT {{host}}/languages/ZZ
{
  "name": "Testish",
  "native_name": "Тестский"
}
HTTP 201
[Asserts]
jsonpath "$.code" == "zz"
jsonpath "$.native_name" == "Тестский"

PUT {{host}}/languages/zz
{
  "name": "Testish"
}
HTTP 200
[Asserts]
jsonpath "$.native_name" == null

GET {{host}}/languages
HTTP 200
[Asserts]
jsonpath "$.items[*].code" contains "zz"
jsonpath "$.items[0].name" == "Arabic"
jsonpath "$.items[6].name" == "Esperanto"

PUT {{host}}/languages/zzz
{
  "name": "Bad"
}
HTTP 422
[Asserts]
jsonpath "$.error.fields.code" exists

DELETE {{host}}/languages/zz
HTTP 204

GET {{host}}/languages/zz
HTTP 404
