# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "NAME1_{{run}}", "email": "n1_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_15", "email": "MAIL1_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAME2_{{run}}", "email": "n2_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_15", "email": "MAIL2_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAME3_{{run}}", "email": "n3_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_15", "email": "MAIL3_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAME4_{{run}}", "email": "n4_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_15", "email": "MAIL4_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAME5_{{run}}", "email": "n5_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_15", "email": "MAIL5_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
