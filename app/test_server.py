import json
import os
import unittest
from http.client import HTTPConnection
from threading import Thread
from unittest.mock import patch

from server import ReleaseServer


class ReleaseTests(unittest.TestCase):
    def start_server(self, **env):
        with patch.dict(os.environ, env, clear=True):
            server = ReleaseServer(("127.0.0.1", 0))
        self.addCleanup(server.server_close)
        thread = Thread(target=server.serve_forever, kwargs={"poll_interval": 0.01})
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(server.shutdown)
        self.address = server.server_address

    def get(self, path, status=200, content_type="application/json"):
        connection = HTTPConnection(*self.address, timeout=2)
        try:
            connection.request("GET", path)
            response = connection.getresponse()
            self.assertEqual(response.status, status)
            self.assertEqual(response.headers.get_content_type(), content_type)
            body = response.read()
            return json.loads(body) if content_type == "application/json" else body.decode()
        finally:
            connection.close()

    def test_defaults(self):
        self.start_server()
        self.assertEqual(self.get("/health"), {"status": "healthy"})
        self.assertEqual(self.get("/version"), {"version": "v1"})

    def test_failed_release_still_reports_version(self):
        self.start_server(VERSION="v2", FAIL_HEALTH="1")
        self.assertEqual(self.get("/health", 503), {"status": "unhealthy"})
        self.assertEqual(self.get("/version"), {"version": "v2"})

    def test_counter_includes_scrapes(self):
        self.start_server()
        metrics = self.get("/metrics", content_type="text/plain")
        self.assertIn("# TYPE release_requests_total counter\n", metrics)
        self.assertIn("release_requests_total 1\n", metrics)
        self.get("/health")
        self.assertIn("release_requests_total 3\n", self.get("/metrics", content_type="text/plain"))

    def test_unknown_route(self):
        self.start_server()
        self.get("/missing", 404)
