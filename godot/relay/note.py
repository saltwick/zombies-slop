"""One bounded request per fresh networkless sandbox. Return a minimal Explorer POST."""
import base64
import io
import json
import math
from pathlib import Path
import re
import sys
import struct
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding
from PIL import Image


def check(condition):
    if not condition:
        raise ValueError


def pairs(items):
    obj = dict(items)
    check(len(obj) == len(items))
    return obj


def short(s, n=80):
    return type(s) is str and len(s) <= n and all(ord(c) >= 32 or c in "\n\t" for c in s)


def number(x):
    return type(x) in (float, int) and math.isfinite(x) and abs(x) <= 1e7


def note(proof, body):
    data = json.loads(body.decode(), object_pairs_hook=pairs)
    check(type(data) is dict and set(data) == {"name", "note", "shot"} and short(data["name"], 32))
    n = data["note"]
    check(type(n) is dict and re.fullmatch("[a-f0-9]{32}", n["id"]) and short(n["words"], 1500))
    check(len(json.dumps(n)) < 22000)
    for key, value in n.items():
        if key in ("time", "map", "room_name", "room", "where", "quality", "platform", "version"):
            check(short(value))
        elif key in ("round", "fps", "zombies", "look", "fov"):
            check(number(value))
        elif key in ("eye", "dir", "screen"):
            check(type(value) is list and len(value) == (2 if key == "screen" else 3) and all(map(number, value)))
        elif key not in ("words", "id"):
            raise ValueError
    if proof:
        key = serialization.load_pem_public_key(Path("/app/owner.pub").read_bytes())
        key.verify(bytes.fromhex(proof.decode()), b"Dead Silly report v1\n"+body, padding.PKCS1v15(), hashes.SHA256())
    else:
        n["from"] = data["name"].strip() or "Player"
    jpeg = base64.b64decode(data["shot"], validate=True)
    check(0 < len(jpeg) <= 390*1024 and jpeg.startswith(b"\xff\xd8\xff") and jpeg.endswith(b"\xff\xd9"))
    Image.MAX_IMAGE_PIXELS = 1600**2
    with Image.open(io.BytesIO(jpeg),formats=["JPEG"]) as image:
        check(max(image.size) <= 1600 and image.mode == "RGB" and not image.info.get("progressive"))
        image.load()
        # A new image carries no EXIF, thumbnails, comments or trailing input.
        clean = Image.frombytes("RGB",image.size,image.tobytes())
        out = io.BytesIO()
        clean.save(out,format="JPEG",quality=82)
        if out.tell() > 390*1024:
            clean.thumbnail((960,960))
            out = io.BytesIO()
            clean.save(out,format="JPEG",quality=70)
        check(out.tell() <= 390*1024)
    payload = {"note":n, "words":n["words"], "shot":base64.b64encode(out.getvalue()).decode()}
    return n["id"].encode() + json.dumps(payload, allow_nan=False).encode()


if __name__ == "__main__":
    source = sys.stdin.buffer
    while header := source.read(6):
        size, proof_len = struct.unpack(">IH",header)
        if not 0 < size <= 550000 or proof_len > 1024:
            break
        proof, body = source.read(proof_len), source.read(size)
        if len(body) != size:
            break
        try:
            check(re.fullmatch(b"[a-f0-9]*", proof))
            payload = note(proof,body)
            check(len(payload) <= 570000)
        except Exception:
            payload = b""
        sys.stdout.buffer.write(struct.pack(">I",len(payload))+payload)
        sys.stdout.buffer.flush()
