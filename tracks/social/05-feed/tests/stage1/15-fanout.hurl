# Wider: one author with 60 followers, one reader who follows 60 authors.

POST {{host}}/users
{ "username": "fo{{run}}_celeb", "email": "fo{{run}}_celeb@example.com", "password": "12345678", "display_name": "CELEB" }
HTTP 201

POST {{host}}/users
{ "username": "fo{{run}}_heavy", "email": "fo{{run}}_heavy@example.com", "password": "12345678", "display_name": "HEAVY" }
HTTP 201

POST {{host}}/users
{ "username": "fo{{run}}_u01", "email": "fo{{run}}_u01@example.com", "password": "12345678", "display_name": "U01" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u01
HTTP 201

POST {{host}}/users/fo{{run}}_u01/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u01/posts
[Options]
delay: 3
{ "text": "post 1", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u1: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u02", "email": "fo{{run}}_u02@example.com", "password": "12345678", "display_name": "U02" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u02
HTTP 201

POST {{host}}/users/fo{{run}}_u02/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u02/posts
[Options]
delay: 3
{ "text": "post 2", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u2: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u03", "email": "fo{{run}}_u03@example.com", "password": "12345678", "display_name": "U03" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u03
HTTP 201

POST {{host}}/users/fo{{run}}_u03/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u03/posts
[Options]
delay: 3
{ "text": "post 3", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u3: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u04", "email": "fo{{run}}_u04@example.com", "password": "12345678", "display_name": "U04" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u04
HTTP 201

POST {{host}}/users/fo{{run}}_u04/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u04/posts
[Options]
delay: 3
{ "text": "post 4", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u4: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u05", "email": "fo{{run}}_u05@example.com", "password": "12345678", "display_name": "U05" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u05
HTTP 201

POST {{host}}/users/fo{{run}}_u05/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u05/posts
[Options]
delay: 3
{ "text": "post 5", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u5: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u06", "email": "fo{{run}}_u06@example.com", "password": "12345678", "display_name": "U06" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u06
HTTP 201

POST {{host}}/users/fo{{run}}_u06/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u06/posts
[Options]
delay: 3
{ "text": "post 6", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u6: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u07", "email": "fo{{run}}_u07@example.com", "password": "12345678", "display_name": "U07" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u07
HTTP 201

POST {{host}}/users/fo{{run}}_u07/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u07/posts
[Options]
delay: 3
{ "text": "post 7", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u7: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u08", "email": "fo{{run}}_u08@example.com", "password": "12345678", "display_name": "U08" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u08
HTTP 201

POST {{host}}/users/fo{{run}}_u08/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u08/posts
[Options]
delay: 3
{ "text": "post 8", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u8: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u09", "email": "fo{{run}}_u09@example.com", "password": "12345678", "display_name": "U09" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u09
HTTP 201

POST {{host}}/users/fo{{run}}_u09/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u09/posts
[Options]
delay: 3
{ "text": "post 9", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u9: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u10", "email": "fo{{run}}_u10@example.com", "password": "12345678", "display_name": "U10" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u10
HTTP 201

POST {{host}}/users/fo{{run}}_u10/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u10/posts
[Options]
delay: 3
{ "text": "post 10", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u10: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u11", "email": "fo{{run}}_u11@example.com", "password": "12345678", "display_name": "U11" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u11
HTTP 201

POST {{host}}/users/fo{{run}}_u11/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u11/posts
[Options]
delay: 3
{ "text": "post 11", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u11: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u12", "email": "fo{{run}}_u12@example.com", "password": "12345678", "display_name": "U12" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u12
HTTP 201

POST {{host}}/users/fo{{run}}_u12/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u12/posts
[Options]
delay: 3
{ "text": "post 12", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u12: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u13", "email": "fo{{run}}_u13@example.com", "password": "12345678", "display_name": "U13" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u13
HTTP 201

POST {{host}}/users/fo{{run}}_u13/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u13/posts
[Options]
delay: 3
{ "text": "post 13", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u13: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u14", "email": "fo{{run}}_u14@example.com", "password": "12345678", "display_name": "U14" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u14
HTTP 201

POST {{host}}/users/fo{{run}}_u14/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u14/posts
[Options]
delay: 3
{ "text": "post 14", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u14: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u15", "email": "fo{{run}}_u15@example.com", "password": "12345678", "display_name": "U15" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u15
HTTP 201

POST {{host}}/users/fo{{run}}_u15/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u15/posts
[Options]
delay: 3
{ "text": "post 15", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u15: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u16", "email": "fo{{run}}_u16@example.com", "password": "12345678", "display_name": "U16" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u16
HTTP 201

POST {{host}}/users/fo{{run}}_u16/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u16/posts
[Options]
delay: 3
{ "text": "post 16", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u16: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u17", "email": "fo{{run}}_u17@example.com", "password": "12345678", "display_name": "U17" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u17
HTTP 201

POST {{host}}/users/fo{{run}}_u17/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u17/posts
[Options]
delay: 3
{ "text": "post 17", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u17: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u18", "email": "fo{{run}}_u18@example.com", "password": "12345678", "display_name": "U18" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u18
HTTP 201

POST {{host}}/users/fo{{run}}_u18/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u18/posts
[Options]
delay: 3
{ "text": "post 18", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u18: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u19", "email": "fo{{run}}_u19@example.com", "password": "12345678", "display_name": "U19" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u19
HTTP 201

POST {{host}}/users/fo{{run}}_u19/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u19/posts
[Options]
delay: 3
{ "text": "post 19", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u19: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u20", "email": "fo{{run}}_u20@example.com", "password": "12345678", "display_name": "U20" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u20
HTTP 201

POST {{host}}/users/fo{{run}}_u20/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u20/posts
[Options]
delay: 3
{ "text": "post 20", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u20: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u21", "email": "fo{{run}}_u21@example.com", "password": "12345678", "display_name": "U21" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u21
HTTP 201

POST {{host}}/users/fo{{run}}_u21/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u21/posts
[Options]
delay: 3
{ "text": "post 21", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u21: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u22", "email": "fo{{run}}_u22@example.com", "password": "12345678", "display_name": "U22" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u22
HTTP 201

POST {{host}}/users/fo{{run}}_u22/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u22/posts
[Options]
delay: 3
{ "text": "post 22", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u22: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u23", "email": "fo{{run}}_u23@example.com", "password": "12345678", "display_name": "U23" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u23
HTTP 201

POST {{host}}/users/fo{{run}}_u23/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u23/posts
[Options]
delay: 3
{ "text": "post 23", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u23: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u24", "email": "fo{{run}}_u24@example.com", "password": "12345678", "display_name": "U24" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u24
HTTP 201

POST {{host}}/users/fo{{run}}_u24/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u24/posts
[Options]
delay: 3
{ "text": "post 24", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u24: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u25", "email": "fo{{run}}_u25@example.com", "password": "12345678", "display_name": "U25" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u25
HTTP 201

POST {{host}}/users/fo{{run}}_u25/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u25/posts
[Options]
delay: 3
{ "text": "post 25", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u25: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u26", "email": "fo{{run}}_u26@example.com", "password": "12345678", "display_name": "U26" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u26
HTTP 201

POST {{host}}/users/fo{{run}}_u26/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u26/posts
[Options]
delay: 3
{ "text": "post 26", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u26: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u27", "email": "fo{{run}}_u27@example.com", "password": "12345678", "display_name": "U27" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u27
HTTP 201

POST {{host}}/users/fo{{run}}_u27/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u27/posts
[Options]
delay: 3
{ "text": "post 27", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u27: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u28", "email": "fo{{run}}_u28@example.com", "password": "12345678", "display_name": "U28" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u28
HTTP 201

POST {{host}}/users/fo{{run}}_u28/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u28/posts
[Options]
delay: 3
{ "text": "post 28", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u28: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u29", "email": "fo{{run}}_u29@example.com", "password": "12345678", "display_name": "U29" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u29
HTTP 201

POST {{host}}/users/fo{{run}}_u29/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u29/posts
[Options]
delay: 3
{ "text": "post 29", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u29: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u30", "email": "fo{{run}}_u30@example.com", "password": "12345678", "display_name": "U30" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u30
HTTP 201

POST {{host}}/users/fo{{run}}_u30/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u30/posts
[Options]
delay: 3
{ "text": "post 30", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u30: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u31", "email": "fo{{run}}_u31@example.com", "password": "12345678", "display_name": "U31" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u31
HTTP 201

POST {{host}}/users/fo{{run}}_u31/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u31/posts
[Options]
delay: 3
{ "text": "post 31", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u31: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u32", "email": "fo{{run}}_u32@example.com", "password": "12345678", "display_name": "U32" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u32
HTTP 201

POST {{host}}/users/fo{{run}}_u32/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u32/posts
[Options]
delay: 3
{ "text": "post 32", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u32: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u33", "email": "fo{{run}}_u33@example.com", "password": "12345678", "display_name": "U33" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u33
HTTP 201

POST {{host}}/users/fo{{run}}_u33/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u33/posts
[Options]
delay: 3
{ "text": "post 33", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u33: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u34", "email": "fo{{run}}_u34@example.com", "password": "12345678", "display_name": "U34" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u34
HTTP 201

POST {{host}}/users/fo{{run}}_u34/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u34/posts
[Options]
delay: 3
{ "text": "post 34", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u34: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u35", "email": "fo{{run}}_u35@example.com", "password": "12345678", "display_name": "U35" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u35
HTTP 201

POST {{host}}/users/fo{{run}}_u35/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u35/posts
[Options]
delay: 3
{ "text": "post 35", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u35: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u36", "email": "fo{{run}}_u36@example.com", "password": "12345678", "display_name": "U36" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u36
HTTP 201

POST {{host}}/users/fo{{run}}_u36/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u36/posts
[Options]
delay: 3
{ "text": "post 36", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u36: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u37", "email": "fo{{run}}_u37@example.com", "password": "12345678", "display_name": "U37" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u37
HTTP 201

POST {{host}}/users/fo{{run}}_u37/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u37/posts
[Options]
delay: 3
{ "text": "post 37", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u37: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u38", "email": "fo{{run}}_u38@example.com", "password": "12345678", "display_name": "U38" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u38
HTTP 201

POST {{host}}/users/fo{{run}}_u38/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u38/posts
[Options]
delay: 3
{ "text": "post 38", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u38: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u39", "email": "fo{{run}}_u39@example.com", "password": "12345678", "display_name": "U39" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u39
HTTP 201

POST {{host}}/users/fo{{run}}_u39/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u39/posts
[Options]
delay: 3
{ "text": "post 39", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u39: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u40", "email": "fo{{run}}_u40@example.com", "password": "12345678", "display_name": "U40" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u40
HTTP 201

POST {{host}}/users/fo{{run}}_u40/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u40/posts
[Options]
delay: 3
{ "text": "post 40", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u40: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u41", "email": "fo{{run}}_u41@example.com", "password": "12345678", "display_name": "U41" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u41
HTTP 201

POST {{host}}/users/fo{{run}}_u41/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u41/posts
[Options]
delay: 3
{ "text": "post 41", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u41: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u42", "email": "fo{{run}}_u42@example.com", "password": "12345678", "display_name": "U42" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u42
HTTP 201

POST {{host}}/users/fo{{run}}_u42/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u42/posts
[Options]
delay: 3
{ "text": "post 42", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u42: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u43", "email": "fo{{run}}_u43@example.com", "password": "12345678", "display_name": "U43" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u43
HTTP 201

POST {{host}}/users/fo{{run}}_u43/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u43/posts
[Options]
delay: 3
{ "text": "post 43", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u43: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u44", "email": "fo{{run}}_u44@example.com", "password": "12345678", "display_name": "U44" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u44
HTTP 201

POST {{host}}/users/fo{{run}}_u44/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u44/posts
[Options]
delay: 3
{ "text": "post 44", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u44: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u45", "email": "fo{{run}}_u45@example.com", "password": "12345678", "display_name": "U45" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u45
HTTP 201

POST {{host}}/users/fo{{run}}_u45/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u45/posts
[Options]
delay: 3
{ "text": "post 45", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u45: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u46", "email": "fo{{run}}_u46@example.com", "password": "12345678", "display_name": "U46" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u46
HTTP 201

POST {{host}}/users/fo{{run}}_u46/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u46/posts
[Options]
delay: 3
{ "text": "post 46", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u46: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u47", "email": "fo{{run}}_u47@example.com", "password": "12345678", "display_name": "U47" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u47
HTTP 201

POST {{host}}/users/fo{{run}}_u47/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u47/posts
[Options]
delay: 3
{ "text": "post 47", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u47: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u48", "email": "fo{{run}}_u48@example.com", "password": "12345678", "display_name": "U48" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u48
HTTP 201

POST {{host}}/users/fo{{run}}_u48/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u48/posts
[Options]
delay: 3
{ "text": "post 48", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u48: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u49", "email": "fo{{run}}_u49@example.com", "password": "12345678", "display_name": "U49" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u49
HTTP 201

POST {{host}}/users/fo{{run}}_u49/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u49/posts
[Options]
delay: 3
{ "text": "post 49", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u49: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u50", "email": "fo{{run}}_u50@example.com", "password": "12345678", "display_name": "U50" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u50
HTTP 201

POST {{host}}/users/fo{{run}}_u50/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u50/posts
[Options]
delay: 3
{ "text": "post 50", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u50: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u51", "email": "fo{{run}}_u51@example.com", "password": "12345678", "display_name": "U51" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u51
HTTP 201

POST {{host}}/users/fo{{run}}_u51/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u51/posts
[Options]
delay: 3
{ "text": "post 51", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u51: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u52", "email": "fo{{run}}_u52@example.com", "password": "12345678", "display_name": "U52" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u52
HTTP 201

POST {{host}}/users/fo{{run}}_u52/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u52/posts
[Options]
delay: 3
{ "text": "post 52", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u52: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u53", "email": "fo{{run}}_u53@example.com", "password": "12345678", "display_name": "U53" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u53
HTTP 201

POST {{host}}/users/fo{{run}}_u53/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u53/posts
[Options]
delay: 3
{ "text": "post 53", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u53: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u54", "email": "fo{{run}}_u54@example.com", "password": "12345678", "display_name": "U54" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u54
HTTP 201

POST {{host}}/users/fo{{run}}_u54/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u54/posts
[Options]
delay: 3
{ "text": "post 54", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u54: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u55", "email": "fo{{run}}_u55@example.com", "password": "12345678", "display_name": "U55" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u55
HTTP 201

POST {{host}}/users/fo{{run}}_u55/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u55/posts
[Options]
delay: 3
{ "text": "post 55", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u55: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u56", "email": "fo{{run}}_u56@example.com", "password": "12345678", "display_name": "U56" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u56
HTTP 201

POST {{host}}/users/fo{{run}}_u56/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u56/posts
[Options]
delay: 3
{ "text": "post 56", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u56: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u57", "email": "fo{{run}}_u57@example.com", "password": "12345678", "display_name": "U57" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u57
HTTP 201

POST {{host}}/users/fo{{run}}_u57/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u57/posts
[Options]
delay: 3
{ "text": "post 57", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u57: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u58", "email": "fo{{run}}_u58@example.com", "password": "12345678", "display_name": "U58" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u58
HTTP 201

POST {{host}}/users/fo{{run}}_u58/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u58/posts
[Options]
delay: 3
{ "text": "post 58", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u58: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u59", "email": "fo{{run}}_u59@example.com", "password": "12345678", "display_name": "U59" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u59
HTTP 201

POST {{host}}/users/fo{{run}}_u59/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u59/posts
[Options]
delay: 3
{ "text": "post 59", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u59: jsonpath "$.id"

POST {{host}}/users
{ "username": "fo{{run}}_u60", "email": "fo{{run}}_u60@example.com", "password": "12345678", "display_name": "U60" }
HTTP 201

POST {{host}}/users/fo{{run}}_celeb/followers
X-Viewer: fo{{run}}_u60
HTTP 201

POST {{host}}/users/fo{{run}}_u60/followers
X-Viewer: fo{{run}}_heavy
HTTP 201

POST {{host}}/users/fo{{run}}_u60/posts
[Options]
delay: 3
{ "text": "post 60", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
u60: jsonpath "$.id"

# the celebrity posts: every follower has it on top within 5 s
POST {{host}}/users/fo{{run}}_celeb/posts
[Options]
delay: 3
{ "text": "hello everyone", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Captures]
cp: jsonpath "$.id"

GET {{host}}/feed
X-Viewer: fo{{run}}_u01
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u02
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u03
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u04
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u05
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u06
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u07
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u08
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u09
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u10
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u11
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u12
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u13
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u14
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u15
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u16
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u17
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u18
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u19
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u20
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u21
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u22
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u23
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u24
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u25
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u26
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u27
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u28
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u29
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u30
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u31
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u32
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u33
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u34
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u35
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u36
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u37
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u38
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u39
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u40
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u41
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u42
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u43
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u44
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u45
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u46
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u47
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u48
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u49
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u50
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u51
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u52
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u53
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u54
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u55
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u56
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u57
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u58
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u59
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_u60
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{cp}}"

# the heavy reader: the newest 50 of 60 authors' posts, then the other 10
GET {{host}}/feed
X-Viewer: fo{{run}}_heavy
[Options]
retry: 25
retry-interval: 200
[Query]
limit: 50
HTTP 200
[Captures]
hc: jsonpath "$.next_cursor"
[Asserts]
jsonpath "$.items" count == 50
jsonpath "$.items[0].id" == "{{u60}}"
jsonpath "$.items[49].id" == "{{u11}}"

GET {{host}}/feed
X-Viewer: fo{{run}}_heavy
[Query]
limit: 50
cursor: {{hc}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 10
jsonpath "$.items[0].id" == "{{u10}}"
jsonpath "$.items[-1:].id" nth 0 == "{{u1}}"
jsonpath "$.next_cursor" == null

