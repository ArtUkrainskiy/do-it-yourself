import re

from . import db
from .errors import ApiError, invalid, not_found


def by_username(cur, username):
    cur.execute("SELECT id, username, display_name, likes_received FROM users WHERE username = %s", (username.lower(),))
    user = cur.fetchone()
    if user is None:
        raise not_found("user")
    return user


def by_id(cur, user_id):
    cur.execute("SELECT id, username, display_name, likes_received FROM users WHERE id = %s", (user_id,))
    return cur.fetchone()


def viewer(cur, req):
    """The user who makes the request: the gateway in front of us puts the username into X-Viewer."""
    if not req.viewer:
        raise ApiError(401, "unauthorized", "X-Viewer is required")
    try:
        return by_username(cur, req.viewer)
    except ApiError:
        raise ApiError(401, "unauthorized", "unknown X-Viewer")


def create(req):
    username, name = req.text("username", 30).lower(), req.text("display_name", 50)
    if not re.fullmatch(r"[a-z0-9_]{3,30}", username):
        raise invalid("username: 3-30 letters, digits or _")
    with db.transaction() as cur:
        cur.execute(
            "INSERT INTO users (username, display_name) VALUES (%s, %s) ON CONFLICT (username) DO NOTHING "
            "RETURNING id, username, display_name, likes_received",
            (username, name),
        )
        user = cur.fetchone()
        if user is None:
            raise ApiError(409, "conflict", "the username is taken")
        return 201, user


def profile(req, username):
    with db.transaction() as cur:
        user = by_username(cur, username)
        cur.execute("SELECT count(*) AS posts_count FROM posts WHERE author_id = %s", (user["id"],))
        return 200, {**user, **cur.fetchone()}
