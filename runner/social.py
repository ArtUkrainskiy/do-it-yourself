"""Timing checks shared by the Social labs' HTTP scenarios and the runner."""
from __future__ import annotations

import json
import time
from concurrent.futures import ThreadPoolExecutor

from . import config, net


def fanout(run_id: str) -> tuple[int, str]:
    """The followers from 15-fanout.hurl all have the same five seconds, starting at publication."""
    prefix = f"fo{run_id}_"
    host = config.settings.app_url
    body = {"text": "hello everyone", "media": [{"kind": "photo", "url": "https://cdn.example.com/p.jpg", "width": 1080, "height": 1080}]}
    try:
        answer = net.request("POST", f"{host}/users/{prefix}celeb/posts", json.dumps(body), status=201)
        deadline = time.monotonic() + 5
        post = json.loads(answer)["id"]
        if not isinstance(post, str) or not post:
            raise ValueError("missing post id")
    except (OSError, ValueError, KeyError, TypeError) as exc:
        return 1, f"cannot publish the celebrity post: {exc}\n"

    def read(viewer: str) -> tuple[int, bool]:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            return 0, False
        try:
            response = net.request("GET", f"{host}/feed?limit=1", viewer=viewer, timeout=min(remaining, 1), status=200)
            return 1, json.loads(response)["items"][0]["id"] == post and time.monotonic() <= deadline
        except (OSError, ValueError, KeyError, TypeError, IndexError):
            return 1, False

    pending = [f"{prefix}u{i:02d}" for i in range(1, 61)]
    requests = 1
    with ThreadPoolExecutor(max_workers=10) as pool:
        while pending and time.monotonic() < deadline:
            results = list(pool.map(read, pending))
            requests += sum(count for count, _ in results)
            pending = [viewer for viewer, (_, visible) in zip(pending, results) if not visible]
            if pending:
                time.sleep(max(0, min(0.1, deadline - time.monotonic())))
    if pending:
        return requests, f"post {post} was not on top within 5 s for: {', '.join(pending)}\n"
    return requests, ""


def scheduled(report: str) -> str:
    """Hurl records every retry. Check visibility and the gateway's actual delivery time against the same publication."""
    try:
        scheduled_at = delivered = visible = None
        for entry in json.loads(report)["entries"]:
            captures = {c["name"]: c["value"] for c in entry["captures"]}
            if "scheduled_at" in captures:
                scheduled_at = net.timestamp(captures["scheduled_at"])
                seen = net.timestamp(entry["calls"][-1]["timings"]["end_call"])
                if captures["visible_stories"] and seen < scheduled_at:
                    return "a scheduled story was visible before published_at"
                if captures["visible_stories"] == 2 and visible is None and all(a["success"] for a in entry.get("asserts", [])):
                    visible = seen
            if captures.get("delivered_at"):
                delivered = net.timestamp(captures["delivered_at"])
        if scheduled_at is None or visible is None or delivered is None:
            return "missing timestamps for scheduled stories or their push"
        if (visible - scheduled_at).total_seconds() > 2:
            return "both stories must be visible within 2 s of published_at"
        if not 0 <= (delivered - scheduled_at).total_seconds() <= 5:
            return "the story push must arrive between published_at and 5 s later"
    except (ValueError, KeyError, TypeError, IndexError) as exc:
        return f"cannot verify scheduled story timing: {exc}"
    return ""
