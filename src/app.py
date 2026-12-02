import os
import sys
from datetime import datetime, timezone
from socket import gethostname
from uuid import uuid4

from flask import Flask

app = Flask(__name__)
started_at = datetime.now(timezone.utc).isoformat()


@app.get("/")
def hello():
    return {
        "message": "Hello world",
        "replica": os.environ.get("CONTAINER_APP_REPLICA_NAME", gethostname()),
        "worker_started_at": started_at,
    }


@app.get("/ready")
def ready():
    return "", 204


@app.post("/log-test")
def log_test():
    test_id = uuid4().hex
    print(f"aca_probe_stdout_{test_id}", flush=True)
    print(f"aca_probe_stderr_{test_id}", file=sys.stderr, flush=True)
    return {"test_id": test_id}
