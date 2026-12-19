#!/usr/bin/env python3
"""Local SMS bridge for qa-matrix runs that serves the coordinator's code file.

Same contract as ../../scripts/sms_code_server.py (GET /sms-code?phone=...), but reads
~/Library/Caches/chein-build/sms-code.txt (written by the coordinator loop) instead of
ssh'ing to TEST Redis. Listens on 127.0.0.1 only. Waits up to 60 s for a fresh code.
"""
import json, os, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse, parse_qs

CODE_FILE = Path(os.environ.get("QA_SMS_CODE_FILE", str(Path.home() / "Library/Caches/chein-build/sms-code.txt")))
PORT = int(os.environ.get("E2E_SMS_BRIDGE_PORT", "18120"))


class H(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        sys.stderr.write("[sms-file-bridge] " + (fmt % args) + "\n")

    def _json(self, status, payload):
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/health":
            return self._json(200, {"ok": True})
        if url.path != "/sms-code":
            return self._json(404, {"error": "not found"})
        started = time.time()
        deadline = started + 60
        while time.time() < deadline:
            try:
                st = CODE_FILE.stat()
                code = "".join(ch for ch in CODE_FILE.read_text() if ch.isdigit())
                # Only a code written after the request (the app just tapped 获取验证码) or within 90 s.
                if code and st.st_mtime >= started - 90:
                    return self._json(200, {"code": code})
            except FileNotFoundError:
                pass
            time.sleep(2)
        return self._json(504, {"error": "no fresh code in " + str(CODE_FILE)})


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
