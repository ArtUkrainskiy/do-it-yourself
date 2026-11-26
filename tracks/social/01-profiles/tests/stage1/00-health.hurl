# The service is alive and the reference data is loaded (`poly test` runs the seed itself).
GET {{host}}/health
HTTP 200

GET {{host}}/countries/DE
HTTP 200
[Asserts]
jsonpath "$.name" == "Germany"

GET {{host}}/languages/en
HTTP 200

GET {{host}}/interests/street-photo
HTTP 200
