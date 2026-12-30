"""The checks and the paperwork of tools/release.sh. Every check that fails ends with one sentence that says what to do."""
import json, os, re, sys, zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pck import Pck

# Read by the engine before any script runs, so a patch comes too late for them.
TOO_EARLY = {"core/boot.gdc", "core/boot.gd.remap", "default_bus_layout.tres", "default_bus_layout.tres.remap"}
BIG = 60 << 20


def stop(why):
    print("STOP: " + why)
    sys.exit(1)


def num(v):
    if not re.fullmatch(r"\d{1,6}\.\d{1,6}\.\d{1,6}", v):
        stop(f'"{v}" is no version. Three numbers with dots, like 0.1.1.')
    return [int(x) for x in v.split(".")]


def bases():
    root = ".builds/base"
    names = os.listdir(root) if os.path.isdir(root) else []
    return sorted((n for n in names if re.fullmatch(r"\d+\.\d+\.\d+", n)), key=num)


def protocol():
    return int(re.search(r"const VERSION := (\d+)", open("net/protocol.gd").read())[1])


def before(kind, version):
    """Cheap checks before anything is built. Prints the full version a patch belongs to."""
    num(version)
    have = re.search(r'^config/version="(.*)"', open("project.godot").read(), re.M)
    if not have or have[1] != version:
        stop(f'project.godot says config/version="{have[1] if have else ""}", you asked for {version}. Set config/version to the version you want to release, then run this again.')
    repo = json.load(open("data/updates.json")).get("github", "")
    if not repo:
        stop('data/updates.json has no "github" yet. Put "owner/repository" there first: a full version without it can never update itself.')
    if os.path.exists(f".builds/release/v{version}"):
        stop(f".builds/release/v{version} is there already. If it was uploaded, take the next version. If not, delete that folder and run this again.")
    old = bases()
    if kind == "full":
        if old and num(version) <= num(old[-1]):
            stop(f"the full version {old[-1]} exists already. A new full version needs a higher number.")
        return
    if not old:
        stop("there is no full version to patch in .builds/base/. Make one with: tools/release.sh --full VERSION")
    base = old[-1]
    if num(version) <= num(base):
        stop(f"{version} is not newer than the full version {base}.")
    for f in ("DeadSilly.pck", "DeadSilly.x86_64"):
        if not os.path.isfile(f".builds/base/{base}/{f}"):
            stop(f".builds/base/{base}/{f} is missing. Take it from DeadSilly-linux.zip of release v{base}.")
    p = Pck(f".builds/base/{base}/DeadSilly.pck")
    if p.version() != base:
        stop(f".builds/base/{base}/DeadSilly.pck is really version {p.version()}. Put back the file from DeadSilly-linux.zip of release v{base}.")
    with os.popen("godot --version") as f:
        engine = f.read().strip()
    if not (engine + ".").startswith(p.engine.removesuffix(".0") + "."):
        stop(f"the full version {base} was made with Godot {p.engine}, this is Godot {engine}. A new Godot needs a new full version: tools/release.sh --full VERSION")
    print(base)


def write(folder, info):
    with open(folder + "/version.json", "w") as f:
        json.dump(info, f, indent="\t")
        f.write("\n")


def pack(folder, target):
    """The folder as a zip, itself included, programs stay programs. Appears under its name only when it is whole."""
    with zipfile.ZipFile(target + ".part", "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for f in sorted(os.listdir(folder)):
            z.write(f"{folder}/{f}", f"{os.path.basename(folder)}/{f}")
    with zipfile.ZipFile(target + ".part") as z:
        if z.testzip():
            stop(f"{target} is broken")
    os.rename(target + ".part", target)


def full(version, folder, pck):
    p = Pck(pck)
    if p.version() != version:
        stop(f"the build says version {p.version()}, not {version}.")
    write(folder, {"format": 1, "version": version, "base": version, "base_id": p.id, "protocol": protocol(), "patch": None})


def patch(version, base, folder, name, sha):
    old, new = Pck(f".builds/base/{base}/DeadSilly.pck"), Pck(f"{folder}/{name}")
    a, b = old.settings(), new.settings() if "project.binary" in new.files else {}
    changed = sorted(k for k in a.keys() | b.keys() if a.get(k) != b.get(k) and k != "application/config/version")
    if changed:
        stop(f"these settings in project.godot changed since {base} and a patch cannot change them: {', '.join(changed)}. Undo that, or make a new full version: tools/release.sh --full VERSION")
    early = sorted(TOO_EARLY & new.files.keys())
    if early:
        stop(f"changed since {base}, but the game reads it before the patch: {', '.join(early)}. Undo that, or make a new full version: tools/release.sh --full VERSION")
    if new.version() != version:
        stop(f"the patch says version {new.version()}, not {version}.")
    size = os.path.getsize(f"{folder}/{name}")
    write(folder, {"format": 1, "version": version, "base": base, "base_id": old.id, "protocol": protocol(), "patch": {"file": name, "size": size, "sha256": sha}})
    gone = sum(new.removed(f) for f in new.files)
    print(f"patch {base} -> {version}: {size / 1e6:.1f} MB, {len(new.files) - gone} files new or changed, {gone} removed")
    if size > BIG:
        print(f"NOTE: that is a big patch. A new full version (tools/release.sh --full VERSION) would make the next ones small again.")
    note = f".builds/base/{base}/version.json"
    was = json.load(open(note))["protocol"] if os.path.isfile(note) else "?"
    shared = sorted({f.split("/")[0] for f in new.files if f.startswith(("net/", "sim/", "core/", "data/", "world/")) and not f.startswith(("world/view/", "data/strings/", "data/copy/")) and f not in ("data/updates.json",)})
    if shared and was == protocol():
        print(f"CHECK: files that host and guests share changed ({', '.join(shared)}), Protocol.VERSION is still {was}. Raise it when {version} cannot play with {base} (docs/UPDATES.md).")


if __name__ == "__main__":
    {"before": before, "full": full, "patch": patch, "pack": pack}[sys.argv[1]](*sys.argv[2:])
