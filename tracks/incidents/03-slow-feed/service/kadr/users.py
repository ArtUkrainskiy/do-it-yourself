import re

from . import db
from .errors import ApiError, invalid, not_found


def by_username(cur, username):
    cur.execute("SELECT id, username, display_name FROM users WHERE lower(username) = lower(%s)", (username,))
    user = cur.fetchone()
    if user is None:
        raise not_found("user")
    return user


def viewer(cur, req):
    """The user who makes the request: the gateway in front of us puts the username into X-Viewer."""
    if not req.viewer:
        raise ApiError(401, "unauthorized", "X-Viewer is required")
    try:
        return by_username(cur, req.viewer)
    except ApiError:
        raise ApiError(401, "unauthorized", "unknown X-Viewer")


def create(req):
    username, name = req.text("username", 30), req.text("display_name", 50)
    if not re.fullmatch(r"[A-Za-z0-9_]{3,30}", username):
        raise invalid("username: 3-30 letters, digits or _")
    with db.transaction() as cur:
        cur.execute("SELECT 1 FROM users WHERE lower(username) = lower(%s)", (username,))
        if cur.fetchone():
            raise ApiError(409, "conflict", "the username is taken")
        cur.execute(
            "INSERT INTO users (username, display_name) VALUES (%s, %s) RETURNING id, username, display_name",
            (username, name),
        )
        return 201, cur.fetchone()


def profile(req, username):
    with db.transaction() as cur:
        user = by_username(cur, username)
        cur.execute("SELECT count(*) AS posts_count FROM posts WHERE author_id = %s", (user["id"],))
        return 200, {**user, **cur.fetchone()}


def _pair(cur, req, username):
    me, other = viewer(cur, req), by_username(cur, username)
    if me["id"] == other["id"]:
        raise invalid("that is you")
    return me["id"], other["id"]


def follow(req, username):
    with db.transaction() as cur:
        cur.execute("INSERT INTO follows (follower_id, target_id) VALUES (%s, %s) ON CONFLICT DO NOTHING", _pair(cur, req, username))
        return 204, None


def unfollow(req, username):
    with db.transaction() as cur:
        cur.execute("DELETE FROM follows WHERE follower_id = %s AND target_id = %s", _pair(cur, req, username))
        return 204, None


def mute(req, username):
    with db.transaction() as cur:
        cur.execute("INSERT INTO mutes (user_id, muted_id) VALUES (%s, %s) ON CONFLICT DO NOTHING", _pair(cur, req, username))
        return 204, None


def unmute(req, username):
    with db.transaction() as cur:
        cur.execute("DELETE FROM mutes WHERE user_id = %s AND muted_id = %s", _pair(cur, req, username))
        return 204, None
