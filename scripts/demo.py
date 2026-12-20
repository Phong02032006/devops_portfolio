"""Run a failed local release and verify recovery without Docker."""

import json
import os
import socket
import subprocess
import sys
import time
from http.client import HTTPConnection
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HOST = "127.0.0.1"


def get(port, path):
    connection = HTTPConnection(HOST, port, timeout=2)
    try:
        connection.request("GET", path)
        response = connection.getresponse()
        return response.status, response.read()
    finally:
        connection.close()


def deploy(port, version, fail_health=False):
    env = dict(os.environ, HOST=HOST, PORT=str(port), VERSION=version,
               FAIL_HEALTH="1" if fail_health else "0")
    server = subprocess.Popen([sys.executable, "app/server.py"], cwd=ROOT, env=env)
    try:
        deadline = time.monotonic() + 5
        while True:
            if server.poll() is not None:
                raise RuntimeError(f"{version} exited with code {server.returncode}")
            try:
                status, body = get(port, "/version")
                break
            except ConnectionRefusedError:
                if time.monotonic() >= deadline:
                    raise RuntimeError(f"{version} did not start within 5 seconds")
                time.sleep(0.05)

        if status != 200 or json.loads(body).get("version") != version:
            raise RuntimeError(f"Expected {version} from /version, got {status}: {body!r}")
        health, _ = get(port, "/health")
        print(f"{version}: /health returned HTTP {health}", flush=True)
        return health
    finally:
        server.terminate()
        try:
            server.wait(timeout=3)
        except subprocess.TimeoutExpired:
            server.kill()
            server.wait()


def main():
    with socket.socket() as sock:
        sock.bind((HOST, 0))
        port = sock.getsockname()[1]

    if deploy(port, "v1") != 200:
        raise RuntimeError("Baseline v1 is unhealthy")
    if deploy(port, "v2", fail_health=True) != 503:
        raise RuntimeError("Expected HTTP 503 from the broken v2 release")

    print("Rejecting v2 and rolling back to v1.", flush=True)
    if deploy(port, "v1") != 200:
        raise RuntimeError("Restored v1 is unhealthy")
    print("Rollback verified: v1 is healthy again.")


if __name__ == "__main__":
    main()
