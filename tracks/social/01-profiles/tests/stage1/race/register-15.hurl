# One of 16 files that run at the same time. Five usernames and five emails (in different case), each registered by
# all 16 files: one 201 per name and per email, the rest 409.

POST {{host}}/users
{ "username": "NAME1_{{run}}", "email": "n1_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s1: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_1_15", "email": "MAIL1_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s2: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAME2_{{run}}", "email": "n2_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s3: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_2_15", "email": "MAIL2_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s4: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAME3_{{run}}", "email": "n3_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s5: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_3_15", "email": "MAIL3_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s6: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAME4_{{run}}", "email": "n4_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s7: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_4_15", "email": "MAIL4_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s8: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "NAME5_{{run}}", "email": "n5_15_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s9: status
[Asserts]
status toString matches /^(201|409)$/

POST {{host}}/users
{ "username": "rm{{run}}_5_15", "email": "MAIL5_{{run}}@example.com", "password": "12345678", "display_name": "15" }
HTTP *
[Captures]
s10: status
[Asserts]
status toString matches /^(201|409)$/

# A 201 is a promise: whoever got it is the one who is registered, and whoever got a 409 is not.

GET {{host}}/users/NAME1_{{run}}
HTTP 200
[Captures]
g1: jsonpath "$.display_name"

GET {{host}}/users/rm{{run}}_1_15
HTTP *
[Captures]
g2: status

GET {{host}}/users/NAME2_{{run}}
HTTP 200
[Captures]
g3: jsonpath "$.display_name"

GET {{host}}/users/rm{{run}}_2_15
HTTP *
[Captures]
g4: status

GET {{host}}/users/NAME3_{{run}}
HTTP 200
[Captures]
g5: jsonpath "$.display_name"

GET {{host}}/users/rm{{run}}_3_15
HTTP *
[Captures]
g6: status

GET {{host}}/users/NAME4_{{run}}
HTTP 200
[Captures]
g7: jsonpath "$.display_name"

GET {{host}}/users/rm{{run}}_4_15
HTTP *
[Captures]
g8: status

GET {{host}}/users/NAME5_{{run}}
HTTP 200
[Captures]
g9: jsonpath "$.display_name"

GET {{host}}/users/rm{{run}}_5_15
HTTP *
[Captures]
g10: status

GET {{host}}/health
[Options]
variable: r1={{s1}}-{{g1}}
variable: r2={{s2}}-{{g2}}
variable: r3={{s3}}-{{g3}}
variable: r4={{s4}}-{{g4}}
variable: r5={{s5}}-{{g5}}
variable: r6={{s6}}-{{g6}}
variable: r7={{s7}}-{{g7}}
variable: r8={{s8}}-{{g8}}
variable: r9={{s9}}-{{g9}}
variable: r10={{s10}}-{{g10}}
HTTP 200
[Asserts]
variable "r1" matches /^(201-15|409-(1|2|3|4|5|6|7|8|9|10|11|12|13|14|16))$/
variable "r2" matches /^(201-200|409-404)$/
variable "r3" matches /^(201-15|409-(1|2|3|4|5|6|7|8|9|10|11|12|13|14|16))$/
variable "r4" matches /^(201-200|409-404)$/
variable "r5" matches /^(201-15|409-(1|2|3|4|5|6|7|8|9|10|11|12|13|14|16))$/
variable "r6" matches /^(201-200|409-404)$/
variable "r7" matches /^(201-15|409-(1|2|3|4|5|6|7|8|9|10|11|12|13|14|16))$/
variable "r8" matches /^(201-200|409-404)$/
variable "r9" matches /^(201-15|409-(1|2|3|4|5|6|7|8|9|10|11|12|13|14|16))$/
variable "r10" matches /^(201-200|409-404)$/
