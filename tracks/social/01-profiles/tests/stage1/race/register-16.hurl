# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "name1_{{run}}", "email": "n1_16_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_16", "email": "mail1_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "name2_{{run}}", "email": "n2_16_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_16", "email": "mail2_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "name3_{{run}}", "email": "n3_16_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_16", "email": "mail3_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "name4_{{run}}", "email": "n4_16_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_16", "email": "mail4_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "name5_{{run}}", "email": "n5_16_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_16", "email": "mail5_{{run}}@example.com", "password": "12345678", "display_name": "16" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
