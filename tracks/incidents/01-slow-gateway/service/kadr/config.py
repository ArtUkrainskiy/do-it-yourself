import os

DATABASE_URL = os.environ.get("DATABASE_URL", "postgresql://polygon:polygon@127.0.0.1:15432/incident_01")
PUSH_URL = os.environ.get("PUSH_URL", "http://127.0.0.1:18090/push")
PORT = int(os.environ.get("PORT", "8080"))

DB_POOL_SIZE = 10
DB_POOL_TIMEOUT = 10        # seconds a request waits for a free connection
