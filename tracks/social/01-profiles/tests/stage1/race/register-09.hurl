# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "NamE1_{{run}}", "email": "n1_9_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_9", "email": "MaiL1_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NamE2_{{run}}", "email": "n2_9_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_9", "email": "MaiL2_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NamE3_{{run}}", "email": "n3_9_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_9", "email": "MaiL3_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NamE4_{{run}}", "email": "n4_9_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_9", "email": "MaiL4_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NamE5_{{run}}", "email": "n5_9_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_9", "email": "MaiL5_{{run}}@example.com", "password": "12345678", "display_name": "9" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
