"""Run inside the empty network namespace. Never contact an actual host service."""
import os
from pathlib import Path
import socket
import sys

def require(condition, reason):
    if not condition:
        sys.exit("FAIL "+reason)

for path in (Path.home()/".ssh",Path.home()/".config",Path("/home"),Path("/run/user"),Path("/root")):
    require(not os.access(path,os.R_OK), "private files")
require(not os.access("/app",os.W_OK) and not os.access("/",os.W_OK), "writable root")
status=Path("/proc/self/status").read_text()
require("NoNewPrivs:\t1" in status and "CapEff:\t0000000000000000" in status, "privileges")
require([name for _,name in socket.if_nameindex()]==["lo"],"shared interfaces")
require(len(Path("/proc/net/route").read_text().strip().splitlines())==1,"external routes")
for port in [22,3773,4317,8090,8398]:
    with socket.socket() as s:
        s.settimeout(.1)
        require(s.connect_ex(("127.0.0.1",port))!=0, "host connection")
print("PASS no home, SSH/config or runtime files, read-only root, no privileges, only isolated loopback, no routes, no access to 22/3773/4317/8090/8398")
