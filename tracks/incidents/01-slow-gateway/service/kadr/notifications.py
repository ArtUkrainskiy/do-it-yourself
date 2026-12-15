"""Notifications: the list in the app and the push to the phone."""
from . import db, push, users

TEXT = {"like": "{name} liked your post", "comment": "{name} commented on your post"}


def create(cur, kind, post, actor, comment_id=None):
    """Tells the author of the post. Nobody is told about their own actions; a second like of the same post by the
    same person (after an unlike) is not news."""
    if post["author_id"] == actor["id"]:
        return
    cur.execute(
        """INSERT INTO notifications (user_id, actor_id, kind, post_id, comment_id) VALUES (%s, %s, %s, %s, %s)
           ON CONFLICT DO NOTHING RETURNING id""",
        (post["author_id"], actor["id"], kind, post["id"], comment_id),
    )
    new = cur.fetchone()
    if new:
        push.send(new["id"], post["author_id"], kind, TEXT[kind].format(name=actor["display_name"]))


def of_viewer(req):
    with db.transaction() as cur:
        me = users.viewer(cur, req)
        cur.execute(
            """SELECT n.id, n.kind, n.post_id, u.username AS actor, n.created_at FROM notifications n
               JOIN users u ON u.id = n.actor_id WHERE n.user_id = %s ORDER BY n.created_at DESC, n.id DESC LIMIT 50""",
            (me["id"],),
        )
        return 200, {"items": cur.fetchall()}
