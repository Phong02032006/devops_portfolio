"""Release status API for the rollback lab."""

import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Lock
from urllib.parse import urlsplit


class ReleaseServer(ThreadingHTTPServer):
    def __init__(self, address):
        super().__init__(address, ReleaseHandler)
        self.version = os.getenv("VERSION", "v1")
        self.fail_health = os.getenv("FAIL_HEALTH") == "1"
        self.requests = 0
        self.lock = Lock()


class ReleaseHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        with self.server.lock:
            self.server.requests += 1
            count = self.server.requests

        path = urlsplit(self.path).path
        if path == "/health":
            if self.server.fail_health:
                self.send_json(503, {"status": "unhealthy"})
            else:
                self.send_json(200, {"status": "healthy"})
        elif path == "/version":
            self.send_json(200, {"version": self.server.version})
        elif path == "/metrics":
            body = (
                "# HELP release_requests_total Total HTTP GET requests including scrapes.\n"
                "# TYPE release_requests_total counter\n"
                f"release_requests_total {count}\n"
            )
            self.respond(200, "text/plain; version=0.0.4; charset=utf-8", body.encode())
        else:
            self.send_json(404, {"error": "Not found"})

    def send_json(self, status, data):
        self.respond(status, "application/json", json.dumps(data).encode())

    def respond(self, status, content_type, body):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    host = os.getenv("HOST", "127.0.0.1")
    with ReleaseServer((host, int(os.getenv("PORT", "8080")))) as server:
        server.serve_forever()
