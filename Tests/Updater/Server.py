"""Loopback fixture. Serve only the selected public feed and test image, never the key."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys
import time

root = Path(sys.argv[1])
archive = "NaiwaPet-0.7.1-macos-arm64.dmg"


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        mode = (root / "case").read_text()
        with (root / "requests").open("a") as log:
            log.write(f"{mode} {self.path} {self.headers.get('User-Agent')}\n")
        slow = False
        if self.path == "/appcast.xml" and mode not in ("offline", "background-error"):
            name = {"current": "current", "background-current": "current",
                    "bad-id": "other", "bad-url": "elsewhere"}.get(mode, "offer")
            data = (root / (name + ".xml")).read_bytes()
            if mode == "bad-feed":
                data = data.replace(b"Q &amp; P", b"Q &amp; K")
            if mode == "cancel-check":
                time.sleep(0.5)
            mime = "application/xml"
        elif self.path == "/download/v0.7.1/" + archive and mode != "broken-download":
            data = (root / archive).read_bytes()
            mime = "application/octet-stream"
            if mode == "bad-archive":
                # Length is unchanged. The signature must reject the modified archive.
                data = bytes([data[0] ^ 1]) + data[1:]
            slow = mode == "cancel-download"
        else:
            self.send_error(404)
            return
        try:
            self.send_response(200)
            self.send_header("Content-Type", mime)
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            for offset in range(0, len(data), 32768):
                self.wfile.write(data[offset:offset + 32768])
                if slow:
                    time.sleep(0.10)
        except (BrokenPipeError, ConnectionResetError):
            pass


with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
    (root / "port").write_text(str(server.server_port))
    server.serve_forever()
