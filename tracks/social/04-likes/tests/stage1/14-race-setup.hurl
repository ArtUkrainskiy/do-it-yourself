# Race setup: an author with three posts (found by text in the race files) and 20 users who will like
# and comment at the same time. Then [race/*] runs all at once, then 14-race-check.

POST {{host}}/users
{ "username": "rc{{run}}_author", "email": "rc{{run}}_author@example.com", "password": "12345678", "display_name": "AUTHOR" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_tap", "email": "rc{{run}}_tap@example.com", "password": "12345678", "display_name": "TAP" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_tog", "email": "rc{{run}}_tog@example.com", "password": "12345678", "display_name": "TOG" }
HTTP 201

POST {{host}}/users/rc{{run}}_author/posts
{ "text": "race likes", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p1: jsonpath "$.id"

POST {{host}}/users/rc{{run}}_author/posts
{ "text": "race taps", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p2: jsonpath "$.id"

POST {{host}}/users/rc{{run}}_author/posts
{ "text": "race toggles", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
p3: jsonpath "$.id"

POST {{host}}/posts/{{p1}}/comments
X-Viewer: rc{{run}}_author
[Options]
delay: 3
{ "text": "reply here" }
HTTP 201
[Captures]
top: jsonpath "$.id"

POST {{host}}/users
{ "username": "rc{{run}}_u01", "email": "rc{{run}}_u01@example.com", "password": "12345678", "display_name": "U01" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u02", "email": "rc{{run}}_u02@example.com", "password": "12345678", "display_name": "U02" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u03", "email": "rc{{run}}_u03@example.com", "password": "12345678", "display_name": "U03" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u04", "email": "rc{{run}}_u04@example.com", "password": "12345678", "display_name": "U04" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u05", "email": "rc{{run}}_u05@example.com", "password": "12345678", "display_name": "U05" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u06", "email": "rc{{run}}_u06@example.com", "password": "12345678", "display_name": "U06" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u07", "email": "rc{{run}}_u07@example.com", "password": "12345678", "display_name": "U07" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u08", "email": "rc{{run}}_u08@example.com", "password": "12345678", "display_name": "U08" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u09", "email": "rc{{run}}_u09@example.com", "password": "12345678", "display_name": "U09" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u10", "email": "rc{{run}}_u10@example.com", "password": "12345678", "display_name": "U10" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u11", "email": "rc{{run}}_u11@example.com", "password": "12345678", "display_name": "U11" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u12", "email": "rc{{run}}_u12@example.com", "password": "12345678", "display_name": "U12" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u13", "email": "rc{{run}}_u13@example.com", "password": "12345678", "display_name": "U13" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u14", "email": "rc{{run}}_u14@example.com", "password": "12345678", "display_name": "U14" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u15", "email": "rc{{run}}_u15@example.com", "password": "12345678", "display_name": "U15" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u16", "email": "rc{{run}}_u16@example.com", "password": "12345678", "display_name": "U16" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u17", "email": "rc{{run}}_u17@example.com", "password": "12345678", "display_name": "U17" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u18", "email": "rc{{run}}_u18@example.com", "password": "12345678", "display_name": "U18" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u19", "email": "rc{{run}}_u19@example.com", "password": "12345678", "display_name": "U19" }
HTTP 201

POST {{host}}/users
{ "username": "rc{{run}}_u20", "email": "rc{{run}}_u20@example.com", "password": "12345678", "display_name": "U20" }
HTTP 201

