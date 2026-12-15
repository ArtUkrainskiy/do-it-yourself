# Posts: create, read, edit, delete; media validation; import with created_at;
# the author's current name; posts of a deleted author are hidden and come back on restore.

POST {{host}}/users
{ "username": "p{{run}}_ann", "email": "p1_{{run}}@example.com", "password": "12345678", "display_name": "Ann", "country": "DE" }
HTTP 201

# the author is case-insensitive; media order and every field are kept; duration_ms and alt are always present
POST {{host}}/users/P{{run}}_ANN/posts
{ "text": "First light",
  "media": [
    { "kind": "photo", "url": "https://cdn.example.com/a.jpg", "width": 1080, "height": 1350, "alt": "Sunrise over the river" },
    {"kind": "video", "url": "https://cdn.example.com/v.mp4", "width": 1080, "height": 1920, "duration_ms": 15000} ] }
HTTP 201
[Captures]
post1: jsonpath "$.id"
created1: jsonpath "$.created_at"
[Asserts]
jsonpath "$.id" isString
jsonpath "$.author.username" == "p{{run}}_ann"
jsonpath "$.author.display_name" == "Ann"
jsonpath "$.text" == "First light"
jsonpath "$.hashtags" count == 0
jsonpath "$.media" count == 2
jsonpath "$.media[0].kind" == "photo"
jsonpath "$.media[0].url" == "https://cdn.example.com/a.jpg"
jsonpath "$.media[0].width" == 1080
jsonpath "$.media[0].height" == 1350
jsonpath "$.media[0].alt" == "Sunrise over the river"
jsonpath "$.media[0].duration_ms" == null
jsonpath "$.media[1].kind" == "video"
jsonpath "$.media[1].duration_ms" == 15000
jsonpath "$.media[1].alt" == null
jsonpath "$.created_at" matches /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/
jsonpath "$.edited_at" == null

GET {{host}}/posts/{{post1}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{post1}}"
jsonpath "$.text" == "First light"
jsonpath "$.created_at" == "{{created1}}"
jsonpath "$.media[0].alt" == "Sunrise over the river"

# text is optional; 10 media is the maximum
POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Asserts]
jsonpath "$.text" == ""
jsonpath "$.media" count == 10

# the limit is 2200 characters, not bytes: 2200 Cyrillic letters are 4400 bytes in UTF-8
POST {{host}}/users/p{{run}}_ann/posts
{ "text": "жжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжжж", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201
[Asserts]
jsonpath "$.text" startsWith "жжж"

# … nor UTF-16 units: 2200 emoji are 4400 of them (JavaScript `.length`)
POST {{host}}/users/p{{run}}_ann/posts
{ "text": "😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 201

POST {{host}}/users/p{{run}}_ann/posts
{ "text": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 422
[Asserts]
jsonpath "$.error.code" == "validation"
jsonpath "$.error.fields.text" exists

# ── media validation ──
POST {{host}}/users/p{{run}}_ann/posts
{ "text": "no media" }
HTTP 422
[Asserts]
jsonpath "$.error.code" == "validation"

POST {{host}}/users/p{{run}}_ann/posts
{ "text": "empty media", "media": [] }
HTTP 422

POST {{host}}/users/p{{run}}_ann/posts
{ "text": "eleven", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}, {"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 422

# video without duration
POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{ "kind": "video", "url": "https://cdn.example.com/v.mp4", "width": 1080, "height": 1920 }] }
HTTP 422

# photo with a duration
POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{ "kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080, "duration_ms": 100 }] }
HTTP 422

# not https
POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{ "kind": "photo", "url": "http://cdn.example.com/p.jpg", "width": 1080, "height": 1080 }] }
HTTP 422

POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{ "kind": "gif", "url": "https://cdn.example.com/p.gif", "width": 10, "height": 10 }] }
HTTP 422

POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{ "kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 0, "height": 1080 }] }
HTTP 422

POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{ "kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 10001 }] }
HTTP 422

# unknown author
POST {{host}}/users/nobody_{{run}}/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 404
[Asserts]
jsonpath "$.error.code" == "not_found"

# ── import from the old app: created_at ──
POST {{host}}/users/p{{run}}_ann/posts
{ "text": "From the old app", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2019-05-01T10:00:00.123Z" }
HTTP 201
[Asserts]
jsonpath "$.created_at" == "2019-05-01T10:00:00.123Z"

# an offset is converted to UTC
POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2019-05-01T12:30:00+02:00" }
HTTP 201
[Asserts]
jsonpath "$.created_at" == "2019-05-01T10:30:00.000Z"

# digits after milliseconds are cut off, not rounded into the next day
POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2019-05-01T23:59:59.9996Z" }
HTTP 201
[Asserts]
jsonpath "$.created_at" == "2019-05-01T23:59:59.999Z"

# the earliest moment allowed
POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2010-01-01T00:00:00Z" }
HTTP 201
[Asserts]
jsonpath "$.created_at" == "2010-01-01T00:00:00.000Z"

POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2099-01-01T00:00:00.000Z" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.created_at" exists

POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "2009-12-31T23:59:59.999Z" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.created_at" exists

POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}], "created_at": "yesterday" }
HTTP 422
[Asserts]
jsonpath "$.error.fields.created_at" exists

# ── edit ──
PATCH {{host}}/posts/{{post1}}
{ "text": "Edited text" }
HTTP 200
[Asserts]
jsonpath "$.text" == "Edited text"
jsonpath "$.media" count == 2
jsonpath "$.created_at" == "{{created1}}"
jsonpath "$.edited_at" isString

# media is replaced as a whole
PATCH {{host}}/posts/{{post1}}
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 200
[Asserts]
jsonpath "$.text" == "Edited text"
jsonpath "$.media" count == 1
jsonpath "$.media[0].kind" == "photo"

PATCH {{host}}/posts/{{post1}}
{ }
HTTP 422

# a failed edit changes nothing: the valid text must not be saved either
PATCH {{host}}/posts/{{post1}}
{ "text": "Should not be saved", "media": [] }
HTTP 422

GET {{host}}/posts/{{post1}}
HTTP 200
[Asserts]
jsonpath "$.text" == "Edited text"
jsonpath "$.media" count == 1

# unknown and malformed ids are a 404, not a 500
PATCH {{host}}/posts/00000000-0000-0000-0000-000000000000
{ "text": "x" }
HTTP 404

GET {{host}}/posts/not-an-id
HTTP 404

# ── the author's current name is shown in old posts ──
PATCH {{host}}/users/p{{run}}_ann
{ "display_name": "Ann B." }
HTTP 200

GET {{host}}/posts/{{post1}}
HTTP 200
[Asserts]
jsonpath "$.author.display_name" == "Ann B."

# a new username too: the old posts follow the profile
PATCH {{host}}/users/p{{run}}_ann
{ "username": "p{{run}}_anna" }
HTTP 200

GET {{host}}/posts/{{post1}}
HTTP 200
[Asserts]
jsonpath "$.author.username" == "p{{run}}_anna"

GET {{host}}/users/p{{run}}_anna/posts
HTTP 200
[Asserts]
jsonpath "$.items[*].id" includes "{{post1}}"

GET {{host}}/users/p{{run}}_ann/posts
HTTP 404

PATCH {{host}}/users/p{{run}}_anna
{ "username": "p{{run}}_ann" }
HTTP 200

# ── posts of a deleted author are hidden, and come back on restore ──
DELETE {{host}}/users/p{{run}}_ann
HTTP 200
[Captures]
ann_id: jsonpath "$.id"

GET {{host}}/posts/{{post1}}
HTTP 404

PATCH {{host}}/posts/{{post1}}
{ "text": "edit while deleted" }
HTTP 404

DELETE {{host}}/posts/{{post1}}
HTTP 404

GET {{host}}/users/p{{run}}_ann/posts
HTTP 404

POST {{host}}/users/p{{run}}_ann/posts
{ "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}] }
HTTP 404

POST {{host}}/users/deleted/{{ann_id}}/restore
HTTP 200

GET {{host}}/posts/{{post1}}
HTTP 200
[Asserts]
jsonpath "$.text" == "Edited text"
jsonpath "$.created_at" == "{{created1}}"

# ── delete ──
DELETE {{host}}/posts/{{post1}}
HTTP 204

GET {{host}}/posts/{{post1}}
HTTP 404

DELETE {{host}}/posts/{{post1}}
HTTP 404
