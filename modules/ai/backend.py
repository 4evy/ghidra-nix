#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p python315

"""Own one headless backend for the lifetime of its stdio MCP bridge"""

import json
import os
import queue
import re
import secrets
import signal
import subprocess
import sys
import threading
import time
from contextlib import closing
from http.client import HTTPConnection, HTTPException
from pathlib import Path


def stop(process):
    if process is None:
        return
    # Launchers can spawn Java or Python, so terminate the owned process group
    try:
        os.killpg(process.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
    try:
        process.wait(timeout=15)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait()


def interrupted(signum, _frame):
    raise SystemExit(128 + signum)


def forward_logs(stream, ready):
    # The pinned backend announces its actual bound ephemeral port
    pattern = re.compile(r"^Serving on .* and 127\.0\.0\.1:([0-9]+)\s*$")
    for line in stream:
        sys.stderr.write(line)
        match = pattern.search(line)
        if match and ready.empty():
            ready.put(int(match[1]))


def wait_for_port(backend, ready, timeout):
    deadline = time.monotonic() + timeout
    while True:
        if backend.poll() is not None:
            raise RuntimeError(
                f"Ghidra backend exited during startup ({backend.returncode})"
            )
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError(
                "Ghidra backend did not announce readiness before startupTimeout"
            )
        try:
            return ready.get(timeout=min(0.1, remaining))
        except queue.Empty:
            continue


def instance_info(port, token):
    # Connect directly to the owned loopback endpoint, without proxies or redirects
    with closing(HTTPConnection("127.0.0.1", port, timeout=10)) as connection:
        connection.request(
            "GET", "/mcp/instance_info", headers={"Authorization": "Bearer " + token}
        )
        response = connection.getresponse()
        if not 200 <= response.status < 300:
            raise RuntimeError(
                f"Headless Ghidra readiness returned HTTP {response.status}"
            )
        info = json.load(response)
    return info.get("data", info)


def main():
    config = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    # Generate credentials only for this backend unless explicitly supplied
    environment = os.environ | {
        "GHIDRA_MCP_AUTH_TOKEN": os.environ.get("GHIDRA_MCP_AUTH_TOKEN", "").strip()
        or secrets.token_urlsafe(32),
        "GHIDRA_MCP_MAXMEM": config["maxMemory"],
        "GHIDRA_MCP_ALLOW_SCRIPTS": "1" if config["allowScripts"] else "0",
        "GHIDRA_MCP_FILE_ROOT": config["fileRoot"] or os.getcwd(),
    }
    backend = None
    bridge = None

    for event in (signal.SIGHUP, signal.SIGTERM, signal.SIGINT):
        signal.signal(event, interrupted)
    try:
        backend = subprocess.Popen(
            config["backend"] + ["--bind", "127.0.0.1", "--port", "0"],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            env=environment,
            start_new_session=True,
            text=True,
            errors="replace",
        )
        ready = queue.Queue(maxsize=1)
        threading.Thread(
            target=forward_logs, args=(backend.stdout, ready), daemon=True
        ).start()
        port = wait_for_port(backend, ready, config["startupTimeout"])
        url = f"http://127.0.0.1:{port}"
        # Readiness must prove the announced endpoint belongs to our backend
        info = instance_info(port, environment["GHIDRA_MCP_AUTH_TOKEN"])
        if info.get("server_kind") != "headless":
            raise RuntimeError(
                "The announced endpoint is not a headless Ghidra backend"
            )
        environment["GHIDRA_MCP_URL"] = url
        bridge = subprocess.Popen(
            config["bridge"] + sys.argv[2:],
            env=environment,
            start_new_session=True,
        )
        while bridge.poll() is None:
            if backend.poll() is not None:
                raise RuntimeError(
                    f"Ghidra backend exited while connected ({backend.returncode})"
                )
            time.sleep(0.1)
        return bridge.returncode if bridge.returncode >= 0 else 128 - bridge.returncode
    finally:
        stop(bridge)
        stop(backend)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, RuntimeError, TimeoutError, ValueError, HTTPException) as error:
        print(f"ghidra-ai backend: {error}", file=sys.stderr)
        sys.exit(1)
