# Race setup: one post, 20 users who like it at the same moment. Then [race/*], then 15-race-check.

PUT {{push}}/_mock/mode
{}
HTTP 200

POST {{host}}/users
{ "username": "nx{{run}}_r", "email": "nx{{run}}_r@example.com", "password": "12345678", "display_name": "R" }
HTTP 201

POST {{host}}/users/nx{{run}}_r/posts
{ "text": "a post", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p: jsonpath "$.id"

POST {{host}}/users
{ "username": "nx{{run}}_u01", "email": "nx{{run}}_u01@example.com", "password": "12345678", "display_name": "U01" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u02", "email": "nx{{run}}_u02@example.com", "password": "12345678", "display_name": "U02" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u03", "email": "nx{{run}}_u03@example.com", "password": "12345678", "display_name": "U03" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u04", "email": "nx{{run}}_u04@example.com", "password": "12345678", "display_name": "U04" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u05", "email": "nx{{run}}_u05@example.com", "password": "12345678", "display_name": "U05" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u06", "email": "nx{{run}}_u06@example.com", "password": "12345678", "display_name": "U06" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u07", "email": "nx{{run}}_u07@example.com", "password": "12345678", "display_name": "U07" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u08", "email": "nx{{run}}_u08@example.com", "password": "12345678", "display_name": "U08" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u09", "email": "nx{{run}}_u09@example.com", "password": "12345678", "display_name": "U09" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u10", "email": "nx{{run}}_u10@example.com", "password": "12345678", "display_name": "U10" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u11", "email": "nx{{run}}_u11@example.com", "password": "12345678", "display_name": "U11" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u12", "email": "nx{{run}}_u12@example.com", "password": "12345678", "display_name": "U12" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u13", "email": "nx{{run}}_u13@example.com", "password": "12345678", "display_name": "U13" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u14", "email": "nx{{run}}_u14@example.com", "password": "12345678", "display_name": "U14" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u15", "email": "nx{{run}}_u15@example.com", "password": "12345678", "display_name": "U15" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u16", "email": "nx{{run}}_u16@example.com", "password": "12345678", "display_name": "U16" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u17", "email": "nx{{run}}_u17@example.com", "password": "12345678", "display_name": "U17" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u18", "email": "nx{{run}}_u18@example.com", "password": "12345678", "display_name": "U18" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u19", "email": "nx{{run}}_u19@example.com", "password": "12345678", "display_name": "U19" }
HTTP 201

POST {{host}}/users
{ "username": "nx{{run}}_u20", "email": "nx{{run}}_u20@example.com", "password": "12345678", "display_name": "U20" }
HTTP 201

