"""시험용 가짜 서버. a=정상 b=401 c=다른 주소로 넘김 d=500 e=모양이 다름. 넘긴 주소로 따라오면 실패한다."""

import json
import os
import subprocess
import sys
import threading
from datetime import date
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "server"))
import serve  # noqa: E402

followed = []


class Fake(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/stolen":
            followed.append(1)
        kind = (self.headers.get("Authorization") or "Bearer ?")[7]
        code = {"a": 200, "b": 401, "c": 307, "d": 500, "e": 200}.get(kind, 400)
        self.send_response(code)
        if code == 307:
            self.send_header("Location", "/stolen")
        self.end_headers()
        self.wfile.write(json.dumps(serve.demo_payload(date.today()) if kind == "a" else {"title": "x"}).encode())

    def log_message(self, *args):
        pass


server = ThreadingHTTPServer(("127.0.0.1", 0), Fake)
threading.Thread(target=server.serve_forever, daemon=True).start()
code = subprocess.run(sys.argv[1:] + ["http://127.0.0.1:%d" % server.server_port], timeout=60).returncode
if followed:
    print("틀림: 넘긴 주소로 따라갔다")
sys.exit(code or bool(followed))
