#!/usr/bin/env python3
"""View the running iOS simulator in a browser at http://localhost:8090.

View only: this shows the simulator's screen, refreshed a few times a second.
Tapping still happens in Xcode or the simulator itself.

Usage: python3 tools/sim-mirror.py [simulator-udid]
"""
import http.server
import subprocess
import sys
import tempfile
import threading
import os

UDID = sys.argv[1] if len(sys.argv) > 1 else "booted"
PORT = 8090
lock = threading.Lock()

PAGE = b"""<!doctype html>
<html><head><meta charset="utf-8"><title>Weelee (native iOS)</title>
<style>
  body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: #1c1c1e; font: 14px -apple-system, sans-serif; color: #aaa; }
  .phone { padding: 12px; background: #000; border-radius: 56px; box-shadow: 0 20px 60px #0008; }
  img { display: block; width: 390px; border-radius: 44px; background: #fff; }
  p { text-align: center; }
</style></head>
<body><div>
  <div class="phone"><img id="screen" alt="Simulator screen"></div>
  <p>Live view of the iOS simulator. Use Xcode or the simulator to tap.</p>
</div>
<script>
  const img = document.getElementById('screen');
  function next() { img.src = '/screen.png?t=' + Date.now(); }
  img.onload = () => setTimeout(next, 250);
  img.onerror = () => setTimeout(next, 1000);
  next();
</script></body></html>"""


def screenshot() -> bytes:
    with lock, tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "s.png")
        subprocess.run(["xcrun", "simctl", "io", UDID, "screenshot", path],
                       check=True, capture_output=True, timeout=10)
        with open(path, "rb") as f:
            return f.read()


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/screen.png"):
            try:
                body, kind = screenshot(), "image/png"
            except Exception:
                self.send_error(503, "Simulator not running")
                return
        else:
            body, kind = PAGE, "text/html; charset=utf-8"
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    print(f"Open http://localhost:{PORT}")
    http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
