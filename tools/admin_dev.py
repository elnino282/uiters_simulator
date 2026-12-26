"""Serves the admin page (game/web/admin, PD-125) on this machine and passes /api/admin to a local game server.

    python tools/admin_dev.py                     http://localhost:8060 -> the server's --admin-port 9083
    python tools/admin_dev.py --port 8070 --api 9093

The page gets the headers deploy/Caddyfile gives it (its :8081 site), so a Content-Security-Policy mistake shows here.
The server: --admin-port 9083 with ADMIN_GOOGLE_CLIENT_ID and ADMIN_ORIGIN=http://localhost:8060 for a real Google login,
or --admin-dev for none (debug builds, 127.0.0.1 only). See docs/NETWORK_DEV.md. Standard library only.
"""
from __future__ import annotations

import argparse
import http.client
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
PAGE = ROOT / "game/web/admin"
CADDYFILE = ROOT / "deploy/Caddyfile"
API = "/api/admin/"
PASSED = ("Origin", "Authorization", "Content-Type")
MAX_BODY = 1 << 20


def admin_site(caddyfile: str) -> str:
    """The text of the `:8081 { … }` site."""
    return re.search(r"^:8081 \{\n(.*?)^\}", caddyfile, re.S | re.M).group(1)


def page_headers(caddyfile: str) -> dict[str, str]:
    """The headers that site sets. HSTS is left out: the browser would then refuse http://localhost."""
    found = dict(re.findall(r'^\theader ([\w-]+) "(.*)"$', admin_site(caddyfile), re.M))
    found.pop("Strict-Transport-Security", None)
    return found


class Handler(SimpleHTTPRequestHandler):
    headers_out: dict[str, str] = {}
    api_port = 9083

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(PAGE), **kwargs)

    def end_headers(self) -> None:
        for name, value in self.headers_out.items():
            self.send_header(name, value)
        super().end_headers()

    def do_POST(self) -> None:
        if not self.path.startswith(API):
            self.send_error(404)
            return
        length = self.headers.get("Content-Length", "")
        if not length.isdecimal() or int(length) > MAX_BODY:
            self.send_error(400)
            return
        body = self.rfile.read(int(length))
        connection = http.client.HTTPConnection("127.0.0.1", self.api_port, timeout=30)
        try:
            connection.request("POST", self.path, body, {name: self.headers[name] for name in PASSED if self.headers[name]})
            answer = connection.getresponse()
            data = answer.read()
        except OSError:
            self.send_error(502)
            return
        finally:
            connection.close()
        self.send_response(answer.status)
        self.send_header("Content-Type", "application/json; charset=utf-8")  # What AdminHttpServer always answers.
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--port", type=int, default=8060)
    parser.add_argument("--api", type=int, default=9083, help="the game server's --admin-port")
    args = parser.parse_args()
    Handler.headers_out = page_headers(CADDYFILE.read_text(encoding="utf-8"))
    Handler.api_port = args.api
    print(f"Admin page: http://localhost:{args.port} (API on 127.0.0.1:{args.api})", flush=True)
    ThreadingHTTPServer(("127.0.0.1", args.port), Handler).serve_forever()


if __name__ == "__main__":
    main()
