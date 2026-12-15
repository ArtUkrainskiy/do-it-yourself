# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "nAmE1_{{run}}", "email": "n1_10_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_10", "email": "mAiL1_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAmE2_{{run}}", "email": "n2_10_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_10", "email": "mAiL2_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAmE3_{{run}}", "email": "n3_10_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_10", "email": "mAiL3_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAmE4_{{run}}", "email": "n4_10_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_10", "email": "mAiL4_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "nAmE5_{{run}}", "email": "n5_10_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_10", "email": "mAiL5_{{run}}@example.com", "password": "12345678", "display_name": "10" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
