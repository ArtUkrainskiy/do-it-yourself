# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "NAmE1_{{run}}", "email": "n1_11_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_11", "email": "MAiL1_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAmE2_{{run}}", "email": "n2_11_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_11", "email": "MAiL2_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAmE3_{{run}}", "email": "n3_11_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_11", "email": "MAiL3_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAmE4_{{run}}", "email": "n4_11_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_11", "email": "MAiL4_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAmE5_{{run}}", "email": "n5_11_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_11", "email": "MAiL5_{{run}}@example.com", "password": "12345678", "display_name": "11" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
