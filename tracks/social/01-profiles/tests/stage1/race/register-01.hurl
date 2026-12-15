# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "Name1_{{run}}", "email": "n1_1_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_1", "email": "Mail1_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "Name2_{{run}}", "email": "n2_1_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_1", "email": "Mail2_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "Name3_{{run}}", "email": "n3_1_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_1", "email": "Mail3_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "Name4_{{run}}", "email": "n4_1_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_1", "email": "Mail4_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "Name5_{{run}}", "email": "n5_1_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_1", "email": "Mail5_{{run}}@example.com", "password": "12345678", "display_name": "1" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
