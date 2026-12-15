# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "nAME1_{{run}}", "email": "n1_14_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_14", "email": "mAIL1_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAME2_{{run}}", "email": "n2_14_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_14", "email": "mAIL2_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAME3_{{run}}", "email": "n3_14_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_14", "email": "mAIL3_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAME4_{{run}}", "email": "n4_14_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_14", "email": "mAIL4_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAME5_{{run}}", "email": "n5_14_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_14", "email": "mAIL5_{{run}}@example.com", "password": "12345678", "display_name": "14" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
