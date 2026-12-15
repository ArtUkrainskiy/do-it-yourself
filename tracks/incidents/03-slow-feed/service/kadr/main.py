"""The HTTP server: routes, JSON, errors, the access log."""
import datetime as dt
import json
import logging
import re
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qsl, unquote, urlparse

from . import config, db, feed, posts, users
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
    ("PUT", r"/users/([^/]+)/follow", users.follow),
    ("DELETE", r"/users/([^/]+)/follow", users.unfollow),
    ("PUT", r"/users/([^/]+)/mute", users.mute),
    ("DELETE", r"/users/([^/]+)/mute", users.unmute),
    ("POST", r"/posts", posts.create),
    ("GET", r"/posts/([^/]+)", posts.get),
    ("POST", r"/posts/([^/]+)/likes", posts.like),
    ("DELETE", r"/posts/([^/]+)/likes", posts.unlike),
    ("GET", r"/feed", feed.page),
]


def to_json(value):
    if isinstance(value, dt.datetime):
        return value.astimezone(dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")
    if isinstance(value, uuid.UUID):
        return str(value)
    raise TypeError(type(value))


class Request:
    def __init__(self, viewer, query, raw):
        self.viewer, self.query, self.raw = viewer, query, raw

    def int(self, name, default, low, high):
        """A number of the query string."""
        value = self.query.get(name, str(default))
        if not value.isdecimal() or not low <= int(value) <= high:
            raise invalid(f"{name}: {low}-{high}")
        return int(value)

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
        url = urlparse(self.path)
        path = unquote(url.path)
        try:
            status, body = self.route(path, Request(self.headers.get("X-Viewer"), dict(parse_qsl(url.query)), raw))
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

    do_GET = do_POST = do_PUT = do_DELETE = handle_request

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
