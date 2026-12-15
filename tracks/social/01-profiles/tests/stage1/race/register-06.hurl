# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "nAMe1_{{run}}", "email": "n1_6_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_6", "email": "mAIl1_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAMe2_{{run}}", "email": "n2_6_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_6", "email": "mAIl2_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAMe3_{{run}}", "email": "n3_6_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_6", "email": "mAIl3_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAMe4_{{run}}", "email": "n4_6_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_6", "email": "mAIl4_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAMe5_{{run}}", "email": "n5_6_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_6", "email": "mAIl5_{{run}}@example.com", "password": "12345678", "display_name": "6" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
