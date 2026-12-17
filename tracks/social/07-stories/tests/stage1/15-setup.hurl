# Create the users and friendships before the clock for scheduled stories starts.
POST {{host}}/users
{ "username": "sc{{run}}_a", "email": "sc{{run}}_a@example.com", "password": "12345678", "display_name": "A" }
HTTP 201

POST {{host}}/users
{ "username": "sc{{run}}_b", "email": "sc{{run}}_b@example.com", "password": "12345678", "display_name": "B" }
HTTP 201

POST {{host}}/users
{ "username": "sc{{run}}_c", "email": "sc{{run}}_c@example.com", "password": "12345678", "display_name": "C" }
HTTP 201

PUT {{host}}/users/sc{{run}}_a/close-friends/sc{{run}}_b
X-Viewer: sc{{run}}_a
[Options]
delay: 3
HTTP 204

PUT {{host}}/users/sc{{run}}_a/close-friends/sc{{run}}_c
X-Viewer: sc{{run}}_a
[Options]
delay: 3
HTTP 204
