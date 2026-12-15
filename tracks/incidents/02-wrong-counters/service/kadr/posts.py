import uuid

from . import db, users
from .errors import ApiError, not_found

POST = """SELECT p.id, u.username AS author, p.text, p.like_count, p.comment_count, p.created_at
          FROM posts p JOIN users u ON u.id = p.author_id"""


def find(cur, post_id):
    try:
        uuid.UUID(post_id)
    except ValueError:
        raise not_found("post")
    cur.execute("SELECT * FROM posts WHERE id = %s", (post_id,))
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


def has_liked(cur, post, user):
    cur.execute("SELECT 1 FROM likes WHERE post_id = %s AND user_id = %s", (post["id"], user["id"]))
    return cur.fetchone() is not None


def set_likes(cur, post, like_count, change):
    """Stores the new number of likes of the post, and what it changes for its author."""
    cur.execute("UPDATE posts SET like_count = %s WHERE id = %s", (like_count, post["id"]))
    author = users.by_id(cur, post["author_id"])
    cur.execute("UPDATE users SET likes_received = %s WHERE id = %s", (author["likes_received"] + change, author["id"]))


def like(req, post_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        post = find(cur, post_id)
        if has_liked(cur, post, me):
            return 200, {"like_count": post["like_count"]}
        cur.execute("INSERT INTO likes (post_id, user_id) VALUES (%s, %s)", (post["id"], me["id"]))
        like_count = post["like_count"] + 1
        set_likes(cur, post, like_count, +1)
        return 201, {"like_count": like_count}


def unlike(req, post_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        post = find(cur, post_id)
        if not has_liked(cur, post, me):
            return 200, {"like_count": post["like_count"]}
        cur.execute("DELETE FROM likes WHERE post_id = %s AND user_id = %s", (post["id"], me["id"]))
        like_count = post["like_count"] - 1
        set_likes(cur, post, like_count, -1)
        return 200, {"like_count": like_count}


def likers(req, post_id):
    with db.transaction() as cur:
        post = find(cur, post_id)
        cur.execute(
            """SELECT u.username, l.created_at AS liked_at FROM likes l JOIN users u ON u.id = l.user_id
               WHERE l.post_id = %s ORDER BY l.created_at, l.id LIMIT 1000""",
            (post["id"],),
        )
        return 200, {"items": cur.fetchall()}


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
        cur.execute("UPDATE posts SET comment_count = %s WHERE id = %s", (post["comment_count"] + 1, post["id"]))
        return 201, {**new, "author": me["username"]}


def delete_comment(req, comment_id):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        try:
            uuid.UUID(comment_id)
        except ValueError:
            raise not_found("comment")
        cur.execute("SELECT id, post_id, author_id FROM comments WHERE id = %s", (comment_id,))
        old = cur.fetchone()
        if old is None:
            raise not_found("comment")
        if old["author_id"] != me["id"]:
            raise ApiError(403, "forbidden", "not your comment")
        cur.execute("DELETE FROM comments WHERE id = %s", (old["id"],))
        post = find(cur, str(old["post_id"]))
        cur.execute("UPDATE posts SET comment_count = %s WHERE id = %s", (post["comment_count"] - 1, post["id"]))
        return 204, None


def comments(req, post_id):
    with db.transaction() as cur:
        post = find(cur, post_id)
        cur.execute(
            """SELECT c.id, u.username AS author, c.text, c.created_at FROM comments c JOIN users u ON u.id = c.author_id
               WHERE c.post_id = %s ORDER BY c.created_at, c.id LIMIT 1000""",
            (post["id"],),
        )
        return 200, {"items": cur.fetchall()}
