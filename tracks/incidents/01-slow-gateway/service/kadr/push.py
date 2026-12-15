"""The client of the push gateway (an external service)."""
import json
import logging
import time
import urllib.error
import urllib.request

from . import config

log = logging.getLogger("kadr.push")
TIMEOUT = 30
ATTEMPTS = 3


def send(notification_id, user_id, kind, text):
    """Delivers a push. The gateway drops a second push with the same Idempotency-Key, so a retry is safe."""
    request = urllib.request.Request(
        config.PUSH_URL,
        data=json.dumps({"user_id": str(user_id), "type": kind, "text": text}).encode(),
        headers={"Content-Type": "application/json", "Idempotency-Key": f"notification-{notification_id}"},
    )
    for attempt in range(1, ATTEMPTS + 1):
        try:
            with urllib.request.urlopen(request, timeout=TIMEOUT):
                return True
        except (urllib.error.URLError, OSError) as e:
            log.warning("push %s, attempt %d: %s", notification_id, attempt, e)
            time.sleep(0.2 * attempt)
    log.error("push %s: giving up", notification_id)
    return False
