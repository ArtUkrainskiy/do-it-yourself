import uuid

from . import db, notifications, users
from .errors import not_found

POST = """SELECT p.id, u.username AS author, p.text, p.like_count, p.comment_count, p.created_at
          FROM posts p JOIN users u ON u.id = p.author_id"""


def find(cur, post_id):
    try:
        uuid.UUID(post_id)
    except ValueError:
        raise not_found("post")
    cur.execute("SELECT id, author_id FROM posts WHERE id = %s", (post_id,))
    post = cur.fetchone()
    if post is None:
        raise not_found("post")
    return post


def create(req):
    text = req.text("text", 2200)
    with db.transaction() as cur:
        author = users.viewer(cur, req)
        cur.execute("INSERT INTO posts (author_id, text) VALUES (%s, %s) RETURNING id", (author["id"], text))
        cur.execute(POST + " WHERE p.id = %s", (cur.fetchone()["id"],))
        return 201, cur.fetchone()


def get(req, post_id):
    with db.transaction() as cur:
        find(cur, post_id)
        cur.execute(POST + " WHERE p.id = %s", (post_id,))
        return 200, cur.fetchone()


def of_user(req, username):
    with db.transaction() as cur:
        author = users.by_username(cur, username)
        cur.execute(POST + " WHERE p.author_id = %s ORDER BY p.created_at DESC, p.id DESC LIMIT 20", (author["id"],))
        return 200, {"items": cur.fetchall()}


def like(req, post_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        post = find(cur, post_id)
        cur.execute(
            "INSERT INTO likes (post_id, user_id) VALUES (%s, %s) ON CONFLICT DO NOTHING RETURNING post_id",
            (post["id"], me["id"]),
        )
        created = cur.fetchone() is not None
        if created:
            cur.execute("UPDATE posts SET like_count = like_count + 1 WHERE id = %s", (post["id"],))
            notifications.create(cur, "like", post, me)
        cur.execute("SELECT like_count FROM posts WHERE id = %s", (post["id"],))
        return 201 if created else 200, cur.fetchone()


def unlike(req, post_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        post = find(cur, post_id)
        cur.execute("DELETE FROM likes WHERE post_id = %s AND user_id = %s RETURNING post_id", (post["id"], me["id"]))
        if cur.fetchone():
            cur.execute("UPDATE posts SET like_count = like_count - 1 WHERE id = %s", (post["id"],))
        cur.execute("SELECT like_count FROM posts WHERE id = %s", (post["id"],))
        return 200, cur.fetchone()


def comment(req, post_id):
    text = req.text("text", 1000)
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        post = find(cur, post_id)
        cur.execute(
            "INSERT INTO comments (post_id, author_id, text) VALUES (%s, %s, %s) RETURNING id, text, created_at",
            (post["id"], me["id"], text),
        )
        new = cur.fetchone()
        cur.execute("UPDATE posts SET comment_count = comment_count + 1 WHERE id = %s", (post["id"],))
        notifications.create(cur, "comment", post, me, new["id"])
        return 201, {**new, "author": me["username"]}


def comments(req, post_id):
    with db.transaction() as cur:
        post = find(cur, post_id)
        cur.execute(
            """SELECT c.id, u.username AS author, c.text, c.created_at FROM comments c JOIN users u ON u.id = c.author_id
               WHERE c.post_id = %s ORDER BY c.created_at, c.id LIMIT 100""",
            (post["id"],),
        )
        return 200, {"items": cur.fetchall()}
