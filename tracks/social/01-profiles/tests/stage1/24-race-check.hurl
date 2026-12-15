# After the race: one account per username and per email, whatever the case of the letters.

GET {{host}}/users?q=name1_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/users?q=name2_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/users?q=name3_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/users?q=name4_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{host}}/users?q=name5_{{run}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

# 16 usernames tried each of the five emails: five accounts
GET {{host}}/users?q=rm{{run}}_&limit=100
HTTP 200
[Asserts]
jsonpath "$.items" count == 5

# the loser gets an ordinary conflict
POST {{host}}/users
{ "username": "Name1_{{run}}", "email": "MAIL1_{{run}}@example.com", "password": "12345678", "display_name": "Late" }
HTTP 409
[Asserts]
jsonpath "$.error.fields.username" exists
jsonpath "$.error.fields.email" exists
