#!/bin/bash
# The in-game feedback from key press to the thread's door, against a small server on this machine: once it takes the note, once it refuses, once there is no address.
cd "$(dirname "$0")/.."; W=$(mktemp -d); trap 'kill $S 2>/dev/null; rm -rf "$W"' EXIT; OUT=0
python3 - "$W" <<'P' & S=$!
import http.server, sys
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(s):
        b = s.rfile.read(int(s.headers["Content-Length"])); ok = s.path == "/yes"
        open(sys.argv[1] + s.path.replace("/", "/got_"), "wb").write(b); s.send_response(202 if ok else 500); s.end_headers()
    def log_message(s, *a): pass
http.server.HTTPServer(("127.0.0.1", 8297), H).serve_forever()
P
one() { NOIMPORT=1 T=60 tools/run.sh --dev --scenario=feedback --port="$2" --res=1600x900 --mute --feedback_dir="$W/$1" "${@:3}" > "$W/$1.log" 2>&1 || OUT=1; echo "== $1"; grep "\[scenario\]\|SCRIPT ERROR\|ERROR" "$W/$1.log"; }
one yes 8291 --feedback_to=http://127.0.0.1:8297/yes --arrives; mkdir -p .shots/feedback/note; cp "$W"/yes/*/* .shots/feedback/note/
one no 8292 --feedback_to=http://127.0.0.1:8297/no & one none 8293 --feedback_to= & wait %2 %3
echo "== the server got"; cat "$W"/got_yes; echo; exit $OUT
