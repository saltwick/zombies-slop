"""Trusted supervisor. Pass an already bound listener to the relay. Only post validated bytes to a fixed Explorer route."""
from ipaddress import ip_address, ip_network
import os
from pathlib import Path
import socket
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
STATE = Path(os.environ["STATE_DIRECTORY"])
TEST_PORT = int(os.environ.get("RELAY_TEST_PORT", "0"))
TRUST = os.environ.get("RELAY_PROXY", "tailscale")
PUBLIC = ROOT.parent / "data/owner.pub"
if TEST_PORT:
    if not 8400 <= TEST_PORT <= 8419 or TEST_PORT == 8405:
        raise SystemExit("Invalid test port")
    PUBLIC = Path(os.environ.get("RELAY_TEST_PUBLIC", PUBLIC))
if TRUST not in ("none", "tailscale", "cloudflare"):
    raise SystemExit("Unknown proxy mode")


def sandbox(files, broker=False):
    args = ["/usr/bin/bwrap","--unshare-all","--unshare-user","--disable-userns","--new-session",
            "--die-with-parent","--cap-drop","ALL","--clearenv","--setenv","HOME","/empty",
            "--setenv","PATH","/usr/bin","--hostname","relay","--ro-bind","/usr","/usr",
            "--symlink","usr/lib","/lib","--symlink","usr/lib64","/lib64","--symlink","usr/bin","/bin",
            "--proc","/proc","--dev","/dev","--dir","/app"]
    if broker:
        args += ["--share-net","--bind",str(STATE),"/state"]
    for src, name in files:
        args += ["--ro-bind",str(src),"/app/"+name]
    return args+["--chdir","/app","--remount-ro","/dev","--remount-ro","/proc","--remount-ro","/","--"]


def target():
    if TEST_PORT:
        return "127.0.0.1", TEST_PORT
    addr = subprocess.check_output(["/usr/bin/tailscale","ip","-4"], timeout=2, stderr=subprocess.DEVNULL).decode().strip()
    if ip_address(addr) not in ip_network("100.64.0.0/10"):
        raise ValueError
    return addr, 8398


def run():
    if "--probe" in sys.argv:
        return subprocess.call(sandbox([(ROOT/"probe.py","probe.py")])+["/usr/bin/python3","-I","/app/probe.py"])
    host, port = target()
    files = [(ROOT/name,name) for name in ["node.js","worker.js","package.json","node_modules/ws"]]
    validate = sandbox([(ROOT/"note.py","note.py"),(PUBLIC,"owner.pub")])+["/usr/bin/python3","-I","/app/note.py"]
    broker = sandbox([(ROOT/"post.py","post.py")],broker=True)+["/usr/bin/python3","-I","/app/post.py",host,str(port)]
    # A closed ring of three pipes. The launcher never handles game data or note bytes.
    reader, writer = os.pipe()
    tasks = []
    try:
        with socket.socket() as listener:
            listener.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
            listener.bind(("127.0.0.1",8405))
            listener.listen(32)
            fd = listener.fileno()
            command = sandbox(files)+["/usr/bin/node","--max-old-space-size=96","/app/node.js",str(fd),TRUST]
            tasks.append(subprocess.Popen(command,pass_fds=(fd,),stdin=reader,stdout=subprocess.PIPE))
        tasks.append(subprocess.Popen(validate,stdin=tasks[0].stdout,stdout=subprocess.PIPE))
        tasks.append(subprocess.Popen(broker,stdin=tasks[1].stdout,stdout=writer))
        os.close(reader)
        os.close(writer)
        tasks[0].stdout.close()
        tasks[1].stdout.close()
        os.wait()
    finally:
        for task in tasks:
            if task.poll() is None:
                task.terminate()
    return 1


if __name__ == "__main__":
    sys.exit(run())
