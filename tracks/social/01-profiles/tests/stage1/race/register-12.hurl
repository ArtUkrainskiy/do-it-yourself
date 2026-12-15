# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "naME1_{{run}}", "email": "n1_12_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_12", "email": "maIL1_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "naME2_{{run}}", "email": "n2_12_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_12", "email": "maIL2_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "naME3_{{run}}", "email": "n3_12_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_12", "email": "maIL3_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "naME4_{{run}}", "email": "n4_12_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_12", "email": "maIL4_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "naME5_{{run}}", "email": "n5_12_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_12", "email": "maIL5_{{run}}@example.com", "password": "12345678", "display_name": "12" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
