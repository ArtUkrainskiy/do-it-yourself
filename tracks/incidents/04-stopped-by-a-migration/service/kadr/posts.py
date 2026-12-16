import uuid

from . import db, users
from .errors import not_found

POST = """SELECT p.id, u.username AS author, p.text, p.like_count, p.comment_count, p.created_at, p.last_activity_at
          FROM posts p JOIN users u ON u.id = p.author_id"""


def check_id(post_id):
    try:
        uuid.UUID(post_id)
    except ValueError:
        raise not_found("post")


def find(cur, post_id):
    check_id(post_id)
    cur.execute(POST + " WHERE p.id = %s", (post_id,))
    post = cur.fetchone()
    if post is None:
        raise not_found("post")
    return post


def create(req):
    text = req.text("text", 2200)
    with db.transaction() as cur:
        author = users.viewer(cur, req)
        cur.execute(
            "INSERT INTO posts (author_id, text, created_at, last_activity_at) VALUES (%s, %s, now(), now()) RETURNING id",
            (author["id"], text),
        )
        return 201, find(cur, str(cur.fetchone()["id"]))


def get(req, post_id):
    with db.transaction() as cur:
        return 200, find(cur, post_id)


def of_user(req, username):
    with db.transaction() as cur:
        author = users.by_username(cur, username)
        cur.execute(POST + " WHERE p.author_id = %s ORDER BY p.created_at DESC, p.id DESC LIMIT 20", (author["id"],))
        return 200, {"items": cur.fetchall()}


def active(req):
    """New in 2.4: what people talk about now. A comment brings an old post back to the top."""
    with db.transaction() as cur:
        cur.execute(POST + " ORDER BY p.last_activity_at DESC, p.id DESC LIMIT 20")
        return 200, {"items": cur.fetchall()}


def like(req, post_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        post = find(cur, post_id)
        cur.execute(
            "INSERT INTO likes (post_id, user_id) VALUES (%s, %s) ON CONFLICT DO NOTHING RETURNING user_id", (post["id"], me["id"])
        )
        if cur.fetchone() is None:
            return 200, {"like_count": post["like_count"]}
        cur.execute("UPDATE posts SET like_count = like_count + 1 WHERE id = %s RETURNING like_count", (post["id"],))
        return 201, cur.fetchone()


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
        cur.execute(
            "UPDATE posts SET comment_count = comment_count + 1, last_activity_at = greatest(last_activity_at, %s) WHERE id = %s",
            (new["created_at"], post["id"]),
        )
        return 201, {**new, "author": me["username"]}


def comments(req, post_id):
    with db.transaction() as cur:
        post = find(cur, post_id)
        cur.execute(
            """SELECT c.id, u.username AS author, c.text, c.created_at FROM comments c JOIN users u ON u.id = c.author_id
               WHERE c.post_id = %s ORDER BY c.created_at, c.id LIMIT 1000""",
            (post["id"],),
        )
        return 200, {"items": cur.fetchall()}
