"""A pretend GitHub for tests and for the rehearsal in tools/release.sh: serves release folders (DIR/v0.1.1/...) on this machine only, with GitHub's links and redirects.
  python3 web.py DIR [port]     prints the address for --update-url. DIR/faults.json, read at every request, can break things:
  {"latest": "v0.1.2", "status": 500, "to": "http://evil.example/", "body": "text for version.json", "rate": bytes per second, "cut": bytes, "flip": true, "hang": true}
"""
import json, os, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.abspath(sys.argv[1])


def faults():
    try:
        with open(os.path.join(ROOT, "faults.json")) as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


def newest():
    names = [d for d in os.listdir(ROOT) if d.startswith("v") and os.path.isdir(os.path.join(ROOT, d))]
    return max(names, key=lambda d: [int(x) for x in d[1:].split(".")])


class Web(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, form, *args):
        print(self.command, self.path, args[1] if len(args) > 1 else "", "agent:", self.headers.get("User-Agent"), flush=True)

    def away(self, to):
        self.send_response(302)
        self.send_header("Location", to)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        bad, part = faults(), self.path.strip("/").split("/")
        here = f"http://{self.headers['Host']}"
        if bad.get("hang"):
            time.sleep(40)
            return
        if part[2:5] == ["releases", "latest", "download"]:      # /owner/repo/releases/latest/download/FILE
            return self.away(f"{here}/{part[0]}/{part[1]}/releases/download/{bad.get('latest') or newest()}/{part[5]}")
        if part[2:4] == ["releases", "download"]:                # /owner/repo/releases/download/TAG/FILE
            return self.away(bad.get("to") or f"{here}/store/{part[4]}/{part[5]}?signature=x%2Fy")
        path = os.path.join(ROOT, *[p for p in self.path.split("?")[0].strip("/").split("/")[1:] if p != ".."])
        if part[0] != "store" or not os.path.isfile(path):
            return self.send_error(404)
        if bad.get("status"):
            return self.send_error(bad["status"])
        with open(path, "rb") as f:
            data = f.read()
        if path.endswith("version.json"):
            data = bad["body"].encode() if "body" in bad else data
            bad = {}
        if bad.get("flip"):
            data = data[:-1] + bytes([data[-1] ^ 255])
        self.send_response(200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        end, step = bad.get("cut", len(data)), max(1, int(bad.get("rate", 1 << 24) / 20))
        try:
            for i in range(0, min(end, len(data)), step):
                self.wfile.write(data[i:min(i + step, end)])
                if "rate" in bad:
                    time.sleep(0.05)
        except (BrokenPipeError, ConnectionResetError):
            pass
        if end < len(data):
            self.close_connection = True


server = ThreadingHTTPServer(("127.0.0.1", int(sys.argv[2]) if len(sys.argv) > 2 else 0), Web)
server.daemon_threads = True
server.handle_error = lambda *_: None  # a game that hangs up in the middle is no news
print(f"http://127.0.0.1:{server.server_port}/test/game", flush=True)
server.serve_forever()
