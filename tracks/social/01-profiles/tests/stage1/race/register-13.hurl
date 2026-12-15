# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "NaME1_{{run}}", "email": "n1_13_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_13", "email": "MaIL1_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NaME2_{{run}}", "email": "n2_13_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_13", "email": "MaIL2_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NaME3_{{run}}", "email": "n3_13_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_13", "email": "MaIL3_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NaME4_{{run}}", "email": "n4_13_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_13", "email": "MaIL4_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NaME5_{{run}}", "email": "n5_13_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_13", "email": "MaIL5_{{run}}@example.com", "password": "12345678", "display_name": "13" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
