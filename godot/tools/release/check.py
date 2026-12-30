"""The updater against real exported Linux builds and a pretend GitHub (web.py), every way it can go wrong. Run by tools/update_check.sh, takes about two minutes.
Works on copies in .builds/update_check/, never on this folder or on your saved games. --keep uses the builds of the last run again. Words after that pick cases."""
import json, os, random, re, shutil, struct, subprocess, sys, threading, time, zlib
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(HERE + "/../..")
W = ROOT + "/.builds/update_check"
KEEP = "--keep" in sys.argv
ONLY = [a for a in sys.argv[1:] if not a.startswith("--")]


# ---- builds ----
def edit(path, a, b):
    s = open(path).read()
    assert a in s, f"{path}: {a!r} not found"
    open(path, "w").write(s.replace(a, b, 1))


def change(name):
    """What a release may bring: another autoload script, a new class, another scene, picture and table, a removed table, a new updater, another protocol."""
    if name == "crash":
        edit("client/app.gd", "\t_load_ui()\n\tif Args", '\tOS.crash("on purpose")\n\t_load_ui()\n\tif Args')
        return
    open("core/probe_class.gd", "w").write('class_name ProbeClass\nextends RefCounted\nstatic func hello() -> String:\n\treturn "yes"\n')
    edit("core/args.gd", "func _init() -> void:\n", f'func _init() -> void:\n\tprint("PROBE {name} args, new class: ", ProbeClass.hello())\n')
    edit("core/updater.gd", "\tprocess_mode = Node.PROCESS_MODE_ALWAYS\n", f'\tprocess_mode = Node.PROCESS_MODE_ALWAYS\n\tprint("PROBE {name} updater")\n')
    edit("main.tscn", 'script = ExtResource("1")', 'script = ExtResource("1")\n\n[node name="ProbeNode" type="Node" parent="."]')
    edit("client/app.gd", "func boot() -> void:\n", f'''func boot() -> void:
	print("PROBE {name} protocol ", Protocol.VERSION, ", scene ", get_tree().root.has_node("Main/ProbeNode"), ", picture ", (load("res://ui/kit/paper.png") as Texture2D).get_size(), ", new picture ", ResourceLoader.exists("res://ui/kit/probe_new.png"), ", new table ", Data.t("probe_new"), ", removed table gone ", not FileAccess.file_exists("res://data/strings/probe_old.json"), ", removed picture gone ", not ResourceLoader.exists("res://ui/kit/probe_old.png"))
''')
    json.dump({"a": 1}, open("data/probe_new.json", "w"))
    os.remove("data/strings/probe_old.json")
    shutil.move("ui/kit/probe_old.png", "ui/kit/probe_new.png")
    os.remove("ui/kit/probe_old.png.import")
    shutil.copy("ui/kit/probe_new.png", "ui/kit/paper.png")
    edit("data/strings/ui.json", '"tagline": "', f'"tagline": "Patched {name}. ')
    if name == "two":
        edit("net/protocol.gd", "const VERSION := 1 ", "const VERSION := 2 ")


def release(folder, args):
    p = subprocess.run(["tools/release.sh", *args], cwd=folder, capture_output=True, text=True)
    return p.returncode, p.stdout + p.stderr


def build():
    shutil.rmtree(W, ignore_errors=True)
    os.makedirs(W + "/src")
    subprocess.run(["rsync", "-a", "--exclude", "/.builds", "--exclude", "/.shots", ROOT + "/", W + "/src/"], check=True)
    os.makedirs(W + "/src/.builds")
    open(W + "/src/.builds/.gdignore", "w").close()
    os.chdir(W + "/src")
    json.dump({"github": "test/game"}, open("data/updates.json", "w"))
    s = open("project.godot").read()
    open("project.godot", "w").write(re.sub(r'config/version=".*"', 'config/version="0.1.0"', s))
    json.dump({"probe": "old"}, open("data/strings/probe_old.json", "w"))
    row = b"\0" + b"\xff\0\0" * 64
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    with open("ui/kit/probe_old.png", "wb") as f: # a red picture, 64 x 32
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", 64, 32, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(row * 32)) + chunk(b"IEND", b""))
    code, out = release(".", ["--full", "0.1.0"])
    if code:
        sys.exit("the full version could not be made:\n" + out)

    def variant(name, version):
        v = f"{W}/v_{name}"
        subprocess.run(["rsync", "-a", "--exclude", "/.builds/release", W + "/src/", v + "/"], check=True)
        code = ("import sys,os; sys.path.insert(0, sys.argv[1]); os.chdir(sys.argv[2]); sys.argv=['x']; import check; check.change(%r)" % name)
        subprocess.run([sys.executable, "-c", code, HERE, v], check=True)
        edit(v + "/project.godot", 'config/version="0.1.0"', f'config/version="{version}"')
        return release(v, [version])

    with ThreadPoolExecutor(3) as pool:
        jobs = {n: pool.submit(variant, n, v) for n, v in (("one", "0.1.1"), ("two", "0.1.2"), ("crash", "0.1.3"))}
    ok(jobs["one"].result()[0] == 0 and jobs["two"].result()[0] == 0, "release.sh makes two updates", jobs["one"].result()[1] + jobs["two"].result()[1])
    ok(jobs["crash"].result()[0] != 0 and "rehearsal failed" in jobs["crash"].result()[1], "release.sh refuses an update that crashes at start", jobs["crash"].result()[1])
    # the crashing one all the same, as if it had been published
    c, o = W + "/v_crash", W + "/v_crash/.builds/release/v0.1.3"
    os.makedirs(o)
    subprocess.run(["godot", "--headless", "--path", c, "--export-patch", "Linux", o + "/DeadSilly-0.1.3.pck", "--patches", c + "/.builds/base/0.1.0/DeadSilly.pck"], capture_output=True)
    sha = subprocess.run(["sha256sum", o + "/DeadSilly-0.1.3.pck"], capture_output=True, text=True).stdout[:64]
    subprocess.run([sys.executable, "tools/release/make.py", "patch", "0.1.3", "0.1.0", o, "DeadSilly-0.1.3.pck", sha], cwd=c, check=True, capture_output=True)


# ---- cases ----
fails, lock = [], threading.Lock()


def ok(good, what, log=""):
    with lock:
        print("ok   " if good else "FAIL ", what, flush=True)
        if not good:
            fails.append(what)
            print("\n".join("        " + s for s in log.strip().splitlines()[-25:]))
    return good


FROM = {"v0.1.0": "src", "v0.1.1": "v_one", "v0.1.2": "v_two", "v0.1.3": "v_crash"}


class Case:
    """One player: own saved games, own pretend GitHub."""

    def __init__(self, name, releases=()):
        self.dir = f"{W}/case/{name}"
        self.name = name
        self.updates = self.dir + "/home/godot/app_userdata/Dead Silly/updates/"
        self.game = self.dir + "/game/DeadSilly.x86_64"
        self.running = []
        os.makedirs(self.dir + "/web")
        os.makedirs(self.dir + "/game")
        for f in ("DeadSilly.pck", "DeadSilly.x86_64"):
            os.link(f"{W}/src/.builds/base/0.1.0/{f}", f"{self.dir}/game/{f}")
        for r in releases:
            self.publish(r)
        self.web = subprocess.Popen([sys.executable, HERE + "/web.py", self.dir + "/web"], stdout=subprocess.PIPE, text=True)
        self.url = self.web.stdout.readline().strip()
        self.asked = []
        threading.Thread(target=lambda: [self.asked.append(s) for s in self.web.stdout], daemon=True).start()

    def publish(self, tag, **changes):
        shutil.copytree(f"{W}/{FROM[changes.pop('like', tag)]}/.builds/release/{changes.pop('folder', tag)}", f"{self.dir}/web/{tag}")
        if changes:
            f = f"{self.dir}/web/{tag}/version.json"
            json.dump(json.load(open(f)) | changes, open(f, "w"))

    def faults(self, **kw):
        json.dump(kw, open(self.dir + "/web/faults.json", "w"))

    def start(self, *args, auto=True, url=None):
        """Starts the game, headless. Its log holds the restarted game too."""
        log = f"{self.dir}/log{len(self.running)}.txt"
        user = [*(["--update-auto"] if auto else []), f"--update-url={url or self.url}", *args]
        p = subprocess.Popen([self.game, "--headless", "--", *user], stdout=open(log, "w"), stderr=subprocess.STDOUT, env={**os.environ, "XDG_DATA_HOME": self.dir + "/home"}, cwd=self.dir)
        self.running.append(p)
        return log

    def until(self, log, words, secs=25.0):
        end = time.time() + secs
        while time.time() < end:
            if re.search(words, open(log).read()):
                return True
            time.sleep(0.05)
        return False

    def play(self, words, *args, secs=25.0, **kw):
        """A start until these words are in the log, then the window is closed (hard). Returns the log."""
        log = self.start(*args, **kw)
        self.until(log, words, secs)
        self.stop()
        return open(log).read()

    def stop(self):
        subprocess.run(["pkill", "-9", "-f", "^" + re.escape(self.dir) + "/game/"])
        for p in self.running:
            p.wait()

    def files(self):
        return sorted(os.listdir(self.updates)) if os.path.isdir(self.updates) else []

    def end(self):
        self.stop()
        self.web.kill()


UP = r"\[update\] {} is up"
PROBES = ["PROBE {} args, new class: yes", "PROBE {} updater", "PROBE {} protocol", "scene true", "picture (64.0, 32.0)", "new picture true", 'new table { "a": 1.0 }', "removed table gone true", "removed picture gone true"]


def has(log, *words):
    return all(w in log for w in words)


def update_then_skip():
    c = Case("update", ["v0.1.0", "v0.1.1"])
    log = c.play(r"0\.1\.1 is up[\s\S]*newest 0\.1\.1: none")
    ok(has(log, "running 0.1.0, newest 0.1.1: patch", "restarting", "[boot] patch 0.1.1 over 0.1.0", "running 0.1.1, newest 0.1.1: none"), "0.1.0 finds 0.1.1, restarts into it, then is current", log)
    ok(has(log, *[p.replace("{}", "one") for p in PROBES]), "it brings scripts, a class, scene, picture, tables and the updater, and takes files away", log)
    ok("SCRIPT ERROR" not in log, "no script errors", log)
    ok(c.files() == ["patch-0.1.1.pck", "state.json"], f"nothing left lying about: {c.files()}")
    ok(all("DeadSilly-Updater" in a for a in c.asked) and len(c.asked) == 8, f"asks only for what it needs and says only DeadSilly-Updater ({len(c.asked)} requests)", "".join(c.asked))
    before = len(c.asked)
    log = c.play("no answer", auto=True, url="http://127.0.0.1:9/test/game")
    ok(has(log, "[boot] patch 0.1.1 over 0.1.0", "0.1.1 is up", "no answer") and len(c.asked) == before, "without a connection the updated game starts all the same", log)
    c.publish("v0.1.2")
    log = c.play(UP.format(r"0\.1\.2"))
    ok(has(log, "running 0.1.1, newest 0.1.2: patch", "[boot] patch 0.1.2 over 0.1.0", "PROBE two protocol 2"), "from 0.1.1 on to 0.1.2, patch over the original files", log)
    ok(c.files() == ["patch-0.1.2.pck", "state.json"], f"the older patch is removed: {c.files()}")
    c.faults(latest="v0.1.1")
    log = c.play("newest 0")
    ok(has(log, "running 0.1.2, newest 0.1.1: none"), "never back to an older version", log)
    log = c.play(UP.format(r"0\.1\.0"), "--no-update", auto=False)
    ok(has(log, "0.1.0 is up, updates are off") and "PROBE" not in log, "--no-update starts the original game", log)
    log = c.play("listening", "--server", f"--port={random.randint(20000, 29000)}", auto=False)
    ok("listening on port" in log and "PROBE" not in log and "patch" not in log, "--server runs the files it was given", log)
    c.end()


def skipped():
    c = Case("skipped", ["v0.1.0", "v0.1.1", "v0.1.2"])
    log = c.play(UP.format(r"0\.1\.2"))
    ok(has(log, "running 0.1.0, newest 0.1.2: patch", "0.1.2 is up") and not any("0.1.1" in a for a in c.asked), "a player who skipped 0.1.1 needs one download", log)
    # another full version over it: the old patch does not fit any more
    s = json.load(open(c.updates + "state.json"))
    json.dump(s | {"base_id": "0" * 64}, open(c.updates + "state.json", "w"))
    open(c.updates + "my notes.txt", "w").write("not the updater's")
    os.remove(c.dir + "/web/v0.1.1/version.json")
    os.remove(c.dir + "/web/v0.1.2/version.json")
    log = c.play("no answer")
    ok(has(log, "0.1.0 is up") and "PROBE" not in log, "a patch for another full version is not loaded", log)
    ok("my notes.txt" in c.files(), "files the updater did not make stay")
    c.end()


def current():
    c = Case("current", ["v0.1.0"])
    log = c.play("newest 0")
    ok(has(log, "running 0.1.0, newest 0.1.0: none") and c.files() == [], "already current: nothing happens", log)
    c.end()


def out_of_reach():
    c = Case("reach", ["v0.1.0", "v0.1.1"])
    secs = {}
    for name, url, hang in (("off", None, False), ("nobody there", "http://127.0.0.1:9/test/game", False), ("no answer ever", None, True)):
        c.faults(hang=True) if hang else None
        t = time.time()
        log = c.start(*(["--no-update"] if name == "off" else []), url=url)
        c.until(log, "0.1.0 is up")
        secs[name] = time.time() - t
        if hang:
            ok(c.until(log, "no answer in time", 15), "a server that never answers is given up", open(log).read())
        c.stop()
    ok(max(secs.values()) - secs["off"] < 0.6, "the menu is there just as fast: " + ", ".join(f"{k} {v:.1f} s" for k, v in secs.items()))
    c.end()


def broken_download():
    c = Case("cut", ["v0.1.0", "v0.1.1"])
    c.faults(rate=60000)
    log = c.start(auto=True)
    ok(c.until(log, UP.format(r"0\.1\.1"), 30), "a slow download (60 KB/s) arrives", open(log).read())
    c.stop()
    shutil.rmtree(c.updates)
    c.faults(cut=100000)
    log = c.play("did not work")
    ok(has(log, "0.1.1 did not work: broken") and log.count("] download:") == 3 and c.files() == [], "a line that goes dead: three tries, then it says so, nothing is kept", log)
    c.faults(status=404)
    log = c.play("did not work")
    ok("no answer: result 0, answer 404" in log or "did not work: broken" in log, "a missing file is no crash", log)
    c.faults(flip=True)
    log = c.play("did not work")
    ok(has(log, "wrong size or checksum", "0.1.1 did not work: damaged") and "restarting" not in log and c.files() == [], "a wrong checksum is thrown away", log)
    c.faults()
    log = c.play(UP.format(r"0\.1\.1"))
    ok("0.1.1 is up" in log, "and once the server is well again it works", log)
    with open(c.updates + "patch-0.1.1.pck", "r+b") as f:
        f.seek(5000)
        f.write(b"rotten")
    log = c.play(UP.format(r"0\.1\.1"))
    ok(has(log, "damaged or gone, starting without it", "0.1.0 is up", "0.1.1 is up"), "a patch that rots on the disk is not loaded but fetched again", log)
    c.end()


def bad_words():
    c = Case("words", ["v0.1.0", "v0.1.1"])
    good = json.load(open(c.dir + "/web/v0.1.1/version.json"))
    for body in ("<html>Not found</html>", "", "[1, 2]", '{"format": 1, "version": "newest"}', json.dumps(good | {"patch": {"file": "../../evil.pck", "size": 5, "sha256": "0" * 64}}), json.dumps(good | {"patch": {}}), json.dumps(good)[:-9]):
        c.faults(body=body)
        log = c.play("no answer")
        ok("version.json makes no sense" in log and "SCRIPT ERROR" not in log and c.files() == [], f"version.json = {body[:44]!r} is ignored", log)
    c.faults(to="http://192.0.2.1/version.json")
    log = c.play("no answer")
    ok("sent somewhere unsafe" in log, "a redirect away from https is not followed", log)
    c.faults()
    c.publish("v0.2.1", like="v0.1.1", folder="v0.1.1", version="0.2.1", base="0.2.0", base_id="ab" * 32)
    log = c.play("newest 0")
    ok("newest 0.2.1: full" in log and c.files() == [], "a patch for another full version is not fetched, the game asks for a fresh download", log)
    c.publish("v0.3.0", like="v0.1.1", folder="v0.1.1", version="0.3.0", format=9)
    log = c.play("newest 0")
    ok("newest 0.3.0: full" in log, "a version.json from the future: fresh download", log)
    c.end()


def crash():
    c = Case("crash", ["v0.1.0", "v0.1.3"])
    log = c.play("on purpose[\\s\\S]*")
    ok(has(log, "[boot] patch 0.1.3 over 0.1.0", "on purpose") and "0.1.3 is up" not in log, "an update that dies at start", log)
    time.sleep(0.5)
    log = c.play("newest 0")
    ok(has(log, "did not reach the menu last time, starting the original 0.1.0", "0.1.0 is up"), "the next start is the original game", log)
    log = c.play("newest 0")
    time.sleep(0.5)
    ok(has(log, "0.1.0 is up", "newest 0.1.3: patch") and not has(log, "restarting") and "on purpose" not in log, "and it stays that way, no loop", log)
    c.publish("v0.1.4", like="v0.1.1", folder="v0.1.1", version="0.1.4")
    log = c.play(UP.format(r"0\.1\.4"))
    ok("0.1.4 is up" in log, "a later good update goes in", log)
    c.end()


def together():
    a, b = Case("host", ["v0.1.0", "v0.1.1"]), Case("guest", ["v0.1.0", "v0.1.1"])
    port = random.randint(20000, 29000)
    for c in (a, b):
        c.play(UP.format(r"0\.1\.1"))
    host = a.start("--host", f"--port={port}", "--map=classic")
    a.until(host, "0.1.1 is up")
    guest = b.start(f"--join=ws://127.0.0.1:{port}")
    good = a.until(host, "somebody joined") and b.until(guest, "0.1.1 is up") # not killed on the way, that would count as a crash
    ok(good and "PROBE one" in open(guest).read() and "PROBE one" in open(host).read(), "an updated guest joins an updated host", open(host).read() + open(guest).read())
    b.stop()
    n = open(host).read().count("somebody joined")
    guest = b.start("--no-update", f"--join=ws://127.0.0.1:{port}", auto=False)
    good = a.until(host, r"(somebody joined[\s\S]*){%d}" % (n + 1))
    ok(good and "PROBE" not in open(guest).read(), "with the same protocol an old guest still joins", open(host).read() + open(guest).read())
    b.stop()
    a.stop()
    a.publish("v0.1.2")
    a.play(UP.format(r"0\.1\.2"))
    host = a.start("--host", f"--port={port}", "--map=classic")
    a.until(host, "0.1.2 is up")
    guest = b.start("--no-update", f"--join=ws://127.0.0.1:{port}", auto=False)
    time.sleep(6)
    ok("PROBE two protocol 2" in open(host).read() and "somebody joined" not in open(host).read(), "with another protocol it is turned away", open(host).read() + open(guest).read())
    # two copies started in the same moment must not take each other for a crash
    b.stop()
    logs = [b.start(), b.start()]
    good = all([b.until(x, UP.format(r"0\.1\.1")) for x in logs])
    ok(good and "did not reach" not in open(logs[0]).read() + open(logs[1]).read(), "two copies starting together both run the update", open(logs[0]).read() + open(logs[1]).read())
    a.end()
    b.end()


CASES = [update_then_skip, skipped, current, out_of_reach, broken_download, bad_words, crash, together]


def main():
    if not (KEEP and os.path.isdir(W + "/v_crash/.builds/release/v0.1.3")):
        build()
    shutil.rmtree(W + "/case", ignore_errors=True)

    def run(case):
        try:
            case()
        except Exception as e:
            ok(False, f"{case.__name__}: {e!r}")

    try:
        with ThreadPoolExecutor(6) as pool: # they mostly wait
            list(pool.map(run, [c for c in CASES if not ONLY or c.__name__ in ONLY]))
    finally:
        subprocess.run(["pkill", "-9", "-f", "^" + re.escape(W) + "/case/"])
        subprocess.run(["pkill", "-9", "-f", re.escape(HERE) + "/web.py"])
    print(f"{len(fails)} failed" if fails else "all good")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
