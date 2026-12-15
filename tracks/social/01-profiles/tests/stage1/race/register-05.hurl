# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "NaMe1_{{run}}", "email": "n1_5_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_5", "email": "MaIl1_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NaMe2_{{run}}", "email": "n2_5_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_5", "email": "MaIl2_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NaMe3_{{run}}", "email": "n3_5_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_5", "email": "MaIl3_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NaMe4_{{run}}", "email": "n4_5_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_5", "email": "MaIl4_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NaMe5_{{run}}", "email": "n5_5_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_5", "email": "MaIl5_{{run}}@example.com", "password": "12345678", "display_name": "5" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
