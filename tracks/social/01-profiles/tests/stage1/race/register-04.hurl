# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "naMe1_{{run}}", "email": "n1_4_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_4", "email": "maIl1_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "naMe2_{{run}}", "email": "n2_4_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_4", "email": "maIl2_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "naMe3_{{run}}", "email": "n3_4_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_4", "email": "maIl3_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "naMe4_{{run}}", "email": "n4_4_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_4", "email": "maIl4_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "naMe5_{{run}}", "email": "n5_4_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_4", "email": "maIl5_{{run}}@example.com", "password": "12345678", "display_name": "4" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
