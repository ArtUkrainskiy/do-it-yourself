"""The home feed: the posts of the people you follow and your own, newest first."""
import base64
import datetime as dt
import uuid

from . import db, posts, users
from .errors import invalid

FEED = """
    SELECT p.id, p.author_id, p.text, p.created_at
    FROM posts p
    WHERE (p.author_id IN (SELECT target_id FROM follows WHERE follower_id = %(me)s) OR p.author_id = %(me)s)
      AND NOT EXISTS (SELECT 1 FROM mutes m WHERE m.user_id = %(me)s AND m.muted_id = p.author_id)
      AND (p.created_at, p.id) < (%(before)s, %(before_id)s)
    ORDER BY p.created_at DESC, p.id DESC
    LIMIT %(limit)s
"""
FIRST_PAGE = (dt.datetime(9999, 1, 1, tzinfo=dt.timezone.utc), uuid.UUID(int=2**128 - 1))


def encode_cursor(post):
    return base64.urlsafe_b64encode(f"{post['created_at'].isoformat()} {post['id']}".encode()).decode()


def decode_cursor(cursor):
    try:
        at, post_id = base64.urlsafe_b64decode(cursor).decode().split(" ")
        return dt.datetime.fromisoformat(at), uuid.UUID(post_id)
    except ValueError:
        raise invalid("cursor")


def page(req):
    limit = req.int("limit", 20, 1, 50)
    before, before_id = decode_cursor(req.query["cursor"]) if "cursor" in req.query else FIRST_PAGE
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        cur.execute(FEED, {"me": me["id"], "before": before, "before_id": before_id, "limit": limit + 1})
        rows = cur.fetchall()
        more, rows = len(rows) > limit, rows[:limit]
        return 200, {
            "items": [posts.show(cur, post, me) for post in rows],
            "next_cursor": encode_cursor(rows[-1]) if more else None,
        }
