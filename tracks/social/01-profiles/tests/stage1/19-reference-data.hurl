# The reference data from fixtures/ has been loaded through your API (the runner seeds it first).
GET {{host}}/countries/DE
HTTP 200
[Asserts]
jsonpath "$.name" == "Germany"

GET {{host}}/languages/en
HTTP 200

GET {{host}}/interests/street-photo
HTTP 200
