"""The HTTP server: routes, JSON, errors, the access log."""
import datetime as dt
import json
import logging
import re
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlparse

from . import config, db, posts, users
from .errors import ApiError, invalid, not_found

log = logging.getLogger("kadr.http")


def health(req):
    with db.transaction() as cur:
        cur.execute("SELECT 1")
    return 200, {"ok": True}


ROUTES = [
    ("GET", r"/health", health),
    ("POST", r"/users", users.create),
    ("GET", r"/users/([^/]+)", users.profile),
    ("GET", r"/users/([^/]+)/posts", posts.of_user),
    ("POST", r"/posts", posts.create),
    ("GET", r"/posts/([^/]+)", posts.get),
    ("POST", r"/posts/([^/]+)/likes", posts.like),
    ("DELETE", r"/posts/([^/]+)/likes", posts.unlike),
    ("GET", r"/posts/([^/]+)/likes", posts.likers),
    ("POST", r"/posts/([^/]+)/comments", posts.comment),
    ("GET", r"/posts/([^/]+)/comments", posts.comments),
    ("DELETE", r"/comments/([^/]+)", posts.delete_comment),
]


def to_json(value):
    if isinstance(value, dt.datetime):
        return value.astimezone(dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")
    if isinstance(value, uuid.UUID):
        return str(value)
    raise TypeError(type(value))


class Request:
    def __init__(self, viewer, raw):
        self.viewer, self.raw = viewer, raw

    def text(self, field, max_length):
        """A required non-empty string of the JSON body."""
        try:
            body = json.loads(self.raw or b"{}")
        except ValueError:
            raise invalid("the body is not JSON")
        value = body.get(field) if isinstance(body, dict) else None
        if not isinstance(value, str) or not value.strip() or len(value) > max_length:
            raise invalid(f"{field}: a string of 1-{max_length} characters is required")
        return value


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    disable_nagle_algorithm = True

    def handle_request(self):
        started = time.monotonic()
        raw = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        path = unquote(urlparse(self.path).path)
        try:
            status, body = self.route(path, Request(self.headers.get("X-Viewer"), raw))
        except ApiError as e:
            status, body = e.status, {"error": {"code": e.code, "message": e.message}}
        except Exception as e:
            log.error("%s %s: %s: %s", self.command, path, type(e).__name__, e)
            status, body = 500, {"error": {"code": "internal", "message": "internal error"}}
        payload = b"" if status == 204 else json.dumps(body, default=to_json).encode()
        try:
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
        except OSError:
            self.close_connection = True          # the client has gone
        log.info("%s %s %d %d ms", self.command, path, status, (time.monotonic() - started) * 1000)

    def route(self, path, req):
        for method, pattern, view in ROUTES:
            match = re.fullmatch(pattern, path)
            if match and method == self.command:
                return view(req, *match.groups())
        raise not_found("route")

    do_GET = do_POST = do_DELETE = handle_request

    def log_message(self, *args):
        pass


class Server(ThreadingHTTPServer):
    daemon_threads = True
    request_queue_size = 128


def main():
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)-7s %(name)s %(message)s")
    db.pool.open(wait=True, timeout=30)
    db.migrate()
    log.info("listening on :%d", config.PORT)
    Server(("0.0.0.0", config.PORT), Handler).serve_forever()


if __name__ == "__main__":
    main()
