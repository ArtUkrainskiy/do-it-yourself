# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "NAme1_{{run}}", "email": "n1_3_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_3", "email": "MAil1_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAme2_{{run}}", "email": "n2_3_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_3", "email": "MAil2_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAme3_{{run}}", "email": "n3_3_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_3", "email": "MAil3_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAme4_{{run}}", "email": "n4_3_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_3", "email": "MAil4_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAme5_{{run}}", "email": "n5_3_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_3", "email": "MAil5_{{run}}@example.com", "password": "12345678", "display_name": "3" }
HTTP *
[Asserts]
status toString matches /^(201|409)$/
