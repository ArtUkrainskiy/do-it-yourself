# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "nAme1_{{run}}", "email": "n1_2_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_2", "email": "mAil1_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAme2_{{run}}", "email": "n2_2_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_2", "email": "mAil2_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAme3_{{run}}", "email": "n3_2_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_2", "email": "mAil3_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAme4_{{run}}", "email": "n4_2_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_2", "email": "mAil4_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAme5_{{run}}", "email": "n5_2_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_2", "email": "mAil5_{{run}}@example.com", "password": "12345678", "display_name": "2" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
