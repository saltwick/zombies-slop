"""Reads Godot 4 .pck files, enough for tools/release.sh: what is in them, their fingerprint, their project settings.
  python3 pck.py id FILE            fingerprint, the same number core/boot.gd works out in the game
  python3 pck.py list FILE          every path with its size, "-" in front of files a patch removes
"""
import hashlib, struct, sys

REMOVED = 2  # flag of an entry that only says "this file is gone"


class Pck:
    def __init__(self, path):
        self.path = path
        with open(path, "rb") as f:
            head = f.read(40)
            if len(head) < 40 or head[:4] != b"GDPC":
                raise SystemExit(f"{path} is no Godot pck")
            self.format, major, minor, patch, self.flags = struct.unpack("<5I", head[4:24])
            if self.format < 3:
                raise SystemExit(f"{path}: pck format {self.format} is too old for this script")
            self.engine = f"{major}.{minor}.{patch}"
            self.base, at = struct.unpack("<2Q", head[24:40])
            f.seek(at)
            table = f.read()
        self.id = hashlib.sha256(table).hexdigest()
        self.files = {}  # path: (offset, size, md5, flags)
        p = 4
        for _ in range(struct.unpack("<I", table[:4])[0]):
            n = struct.unpack("<I", table[p:p + 4])[0]
            name = table[p + 4:p + 4 + n].rstrip(b"\0").decode().removeprefix("res://")
            p += 4 + n
            off, size = struct.unpack("<2Q", table[p:p + 16])
            self.files[name] = (off, size, table[p + 16:p + 32].hex(), struct.unpack("<I", table[p + 32:p + 36])[0])
            p += 36

    def removed(self, name):
        return bool(self.files[name][3] & REMOVED)

    def read(self, name):
        off, size, _, _ = self.files[name]
        with open(self.path, "rb") as f:
            f.seek(off + (self.base if self.flags & 2 else 0))
            return f.read(size)

    def settings(self):
        """project.binary as {name: raw bytes}. Raw is enough to see what differs."""
        b = self.read("project.binary")
        assert b[:4] == b"ECFG", "project.binary looks different than expected"
        out, p = {}, 8
        for _ in range(struct.unpack("<I", b[4:8])[0]):
            n = struct.unpack("<I", b[p:p + 4])[0]
            key = b[p + 4:p + 4 + n].decode()
            p += 4 + n
            n = struct.unpack("<I", b[p:p + 4])[0]
            out[key] = b[p + 4:p + 4 + n]
            p += 4 + n
        return out

    def version(self):
        raw = self.settings().get("application/config/version", b"")
        return raw[8:8 + struct.unpack("<I", raw[4:8])[0]].decode() if len(raw) >= 8 else ""


if __name__ == "__main__":
    p = Pck(sys.argv[2])
    if sys.argv[1] == "id":
        print(p.id)
    else:
        print(f"# engine {p.engine}, pck format {p.format}, version {p.version() if 'project.binary' in p.files else '?'}, {len(p.files)} files, id {p.id}")
        for name in sorted(p.files):
            print("-" if p.removed(name) else " ", p.files[name][1], name)
