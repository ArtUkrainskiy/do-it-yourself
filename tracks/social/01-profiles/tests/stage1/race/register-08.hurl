# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "namE1_{{run}}", "email": "n1_8_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_8", "email": "maiL1_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "namE2_{{run}}", "email": "n2_8_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_8", "email": "maiL2_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "namE3_{{run}}", "email": "n3_8_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_8", "email": "maiL3_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "namE4_{{run}}", "email": "n4_8_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_8", "email": "maiL4_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "namE5_{{run}}", "email": "n5_8_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_8", "email": "maiL5_{{run}}@example.com", "password": "12345678", "display_name": "8" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
