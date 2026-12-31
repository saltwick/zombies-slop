"""Only this tiny broker can contact Explorer. One numeric destination and one POST path."""
import ctypes
import http.client
import json
import os
from pathlib import Path
import re
import struct
import sys
import time

LEDGER = Path("/state/receipts.json")
MAX_NOTES = 384
DAY_LIMIT = 48
HOST, PORT = sys.argv[1], int(sys.argv[2])


def limit_tcp():
    # Landlock ABI 4+, Linux x86_64/aarch64. Deny bind, allow connect only to Explorer's TCP port.
    if os.uname().machine not in ("x86_64", "aarch64"):
        raise SystemExit("Unsupported sandbox architecture")
    libc = ctypes.CDLL(None, use_errno=True)
    call = libc.syscall
    rules = struct.pack("QQ", 0, 3)
    allow = struct.pack("QQ", 2, PORT)
    fd = call(444, rules, len(rules), 0)
    if fd < 0 or call(445, fd, 2, allow, 0) or call(446, fd, 0):
        raise SystemExit("Landlock TCP policy unavailable")
    os.close(fd)


def record(ledger):
    temp = LEDGER.with_suffix(".new")
    temp.write_text(json.dumps(ledger))
    temp.replace(LEDGER)


def submit(uid, payload):
    if not re.fullmatch("[a-f0-9]{32}",uid):
        return 2
    ledger = json.loads(LEDGER.read_text()) if LEDGER.exists() else {}
    day = int(time.time()//86400)
    ledger = {k:v for k,v in ledger.items() if day - v["day"] < 30}  # The total is per 30 days, not for ever.
    if uid in ledger:
        if ledger[uid]["done"]:
            return 1
    else:
        if len(ledger) >= MAX_NOTES or sum(v["day"] == day for v in ledger.values()) >= DAY_LIMIT:
            return 3
        ledger[uid] = {"day":day,"done":False}
        record(ledger)  # Reserve before POST. A lost response must not evade the budget.
    conn = http.client.HTTPConnection(HOST, PORT, timeout=6)
    try:
        conn.request("POST","/api/note",payload,{"Content-Type":"application/json","X-Dead-Silly":"feedback"})
        if not 200 <= conn.getresponse().status < 300:
            return 0
        ledger[uid]["done"] = True
        record(ledger)
        return 1
    finally:
        conn.close()


if __name__ == "__main__":
    limit_tcp()
    if not LEDGER.exists():
        record({})
    while header := sys.stdin.buffer.read(4):
        size, = struct.unpack(">I",header)
        if size > 570000:
            break
        frame = sys.stdin.buffer.read(size)
        if len(frame) != size:
            break
        try:
            result = submit(frame[:32].decode(), frame[32:]) if size > 32 else 2
        except (OSError, ValueError, http.client.HTTPException):
            result = 0
        sys.stdout.buffer.write(bytes([result]))
        sys.stdout.buffer.flush()
