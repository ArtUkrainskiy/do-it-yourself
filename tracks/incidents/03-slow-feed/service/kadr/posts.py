import uuid

from . import db, users
from .errors import not_found


def find(cur, post_id):
    try:
        uuid.UUID(post_id)
    except ValueError:
        raise not_found("post")
    cur.execute("SELECT id, author_id, text, created_at FROM posts WHERE id = %s", (post_id,))
    post = cur.fetchone()
    if post is None:
        raise not_found("post")
    return post


def show(cur, post, me):
    """A post as the app gets it: with its author and its likes."""
    cur.execute("SELECT username, display_name FROM users WHERE id = %s", (post["author_id"],))
    author = cur.fetchone()
    cur.execute("SELECT count(*) AS n FROM likes WHERE post_id = %s", (post["id"],))
    like_count = cur.fetchone()["n"]
    cur.execute("SELECT 1 FROM likes WHERE user_id = %s AND post_id = %s", (me["id"], post["id"]))
    return {
        "id": post["id"],
        "author": author,
        "text": post["text"],
        "like_count": like_count,
        "liked_by_me": cur.fetchone() is not None,
        "created_at": post["created_at"],
    }


def create(req):
    text = req.text("text", 2200)
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        cur.execute("INSERT INTO posts (author_id, text) VALUES (%s, %s) RETURNING *", (me["id"], text))
        return 201, show(cur, cur.fetchone(), me)


def get(req, post_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        return 200, show(cur, find(cur, post_id), me)


def like(req, post_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        post = find(cur, post_id)
        cur.execute("INSERT INTO likes (user_id, post_id) VALUES (%s, %s) ON CONFLICT DO NOTHING RETURNING post_id", (me["id"], post["id"]))
        return 201 if cur.fetchone() else 200, None


def unlike(req, post_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        post = find(cur, post_id)
        cur.execute("DELETE FROM likes WHERE user_id = %s AND post_id = %s", (me["id"], post["id"]))
        return 204, None
