"""Immutable local edits of an existing Hoshira layer, without loading ONNX.

Stroke rasterization adapted from Trendorin/yami v4.0.1 shell/src/maskedit.rs.
MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
"""
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import re
import runpy
import shutil
import signal
import sys
import tempfile


def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def checked(token):
    if not isinstance(token, str) or not re.fullmatch("[0-9a-f]{64}", token):
        raise ValueError("invalid layer id")
    return token


def revision(source_hash, mask_hash, parent):
    return hashlib.sha256(("manual-v1:" + source_hash + mask_hash + parent).encode()).hexdigest()


def manual_parent(root, token=None):
    """Used by layer_worker --lookup. No Pillow, NumPy or model imports here."""
    dst = root / checked(token) if token is not None else root
    try:
        if dst.is_symlink() or not (dst / "front.png").is_file():
            return ""
        with (dst / "manual.json").open() as file:
            info = json.loads(file.read(1024))
        parent = checked(info["parent"])
        if revision(checked(info["source"]), digest(dst / "mask.png"), parent) == dst.name:
            return parent
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return ""


def manual_valid(source, dst):
    parent = manual_parent(dst)
    return bool(parent) and revision(digest(source), digest(dst / "mask.png"), parent) == dst.name


def validate(source, root, token):
    dst = root / checked(token)
    parent = manual_parent(dst) if (dst / "manual.json").exists() else token
    base = root / checked(parent)
    if dst.is_symlink() or base.is_symlink() or not (base / "front.png").is_file():
        raise ValueError("missing base")
    worker = runpy.run_path(str(Path(__file__).with_name("layer_worker.py")))
    # The second branch keeps balanced-v1 installations usable during migration.
    valid = (worker["profile_for"](source, parent) if "profile_for" in worker
             else worker["key"](source) == parent)
    if not valid or (token != parent and not manual_valid(source, dst)):
        raise ValueError("stale source")
    return parent


def unit(number):
    if not isinstance(number, (float, int)) or not 0 <= number <= 1:
        raise ValueError("expected normalized coordinate")
    return number


def paint(mask, stroke):
    """All points use normalized source coordinates, independent of output scale."""
    from PIL import Image, ImageDraw, ImageFilter

    w, h = mask.size
    points = [(unit(x) * w, unit(y) * h) for x, y in stroke["points"]]
    solid = stroke["tool"] == "brush"
    if not points or not solid and (stroke["tool"] != "lasso" or len(points) < 3):
        raise ValueError("invalid path")
    radius = unit(stroke["radius"]) * min(w, h) if solid else 0
    pad = math.ceil(radius) + 5
    left = max(0, math.floor(min(x for x, _ in points)) - pad)
    top = max(0, math.floor(min(y for _, y in points)) - pad)
    width = min(w, math.ceil(max(x for x, _ in points)) + pad) - left
    height = min(h, math.ceil(max(y for _, y in points)) + pad) - top
    # Keep supersampling local and bound temporary memory on large source images.
    scale = 1 if not stroke["smooth"] else (4 if width * height <= 4_000_000 else 2)
    points = [(round((x-left)*scale), round((y-top)*scale)) for x, y in points]
    coverage = Image.new("L", (width * scale, height * scale))
    draw = ImageDraw.Draw(coverage)
    if solid:
        r = max(1, round(radius * scale))
        draw.line(points, fill=255, width=r*2, joint="curve")
        for x, y in (points[0], points[-1]):
            draw.ellipse((x-r, y-r, x+r, y+r), fill=255)
    else:
        draw.polygon(points, fill=255)
    if scale > 1:
        coverage = coverage.resize((width, height), Image.Resampling.BOX)
        coverage = coverage.filter(ImageFilter.GaussianBlur(.85))
    mask.paste(0 if stroke["erase"] else 255, (left, top, left+width, top+height), coverage)


def edit(source, root, token, request):
    from PIL import Image, ImageOps

    parent = validate(source, root, token)
    base = root / parent
    current = root / token
    with Image.open(current / "mask.png") as existing:
        w, h = existing.size
        if w*h > 40_000_000 or max(w,h) > min(w,h)*5:
            raise ValueError("invalid size")
        if request is None:
            return {"width": w, "height": h, "parent": parent}
    if request["reset"]:
        current = base
    strokes = request["strokes"]
    if not strokes:
        return {"token": current.name}
    if len(strokes) > 1024 or sum(len(s["points"]) for s in strokes) > 200_000:
        raise ValueError("too many points")
    with Image.open(current / "mask.png") as original:
        mask = original.convert("L")
    for stroke in strokes:
        paint(mask, stroke)
    source_hash = digest(source)
    with tempfile.TemporaryDirectory(dir=root) as directory:
        tmp = Path(directory)
        mask.save(tmp / "mask.png", compress_level=2)
        target = revision(source_hash, digest(tmp / "mask.png"), parent)
        dst = root / target
        with Image.open(source) as original:
            if original.width * original.height > 40_000_000:
                raise ValueError("image too large")
            front = ImageOps.exif_transpose(original).convert("RGB")
        if front.size != mask.size:
            raise ValueError("inconsistent layer dimensions")
        front.putalpha(mask)
        front.save(tmp / "front.png", compress_level=2)
        shutil.copyfile(base / "depth.png", tmp / "depth.png")
        (tmp / "manual.json").write_text(json.dumps({"parent": parent, "source": source_hash}))
        with (root / "worker.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            if validate(source, root, token) != parent or digest(source) != source_hash:
                raise ValueError("source changed")
            if not dst.exists():
                os.rename(tmp, dst)
            elif not manual_valid(source, dst):
                raise ValueError("corrupt revision")
    return {"token": target}


if __name__ == "__main__":
    os.umask(0o077)
    # Let TemporaryDirectory clean up an interrupted save.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    try:
        path, cache = map(Path, sys.argv[1:3])
        payload = json.loads(sys.stdin.buffer.readline(12_000_000)) if sys.argv[4] == "save" else None
        print(json.dumps(edit(path, cache, sys.argv[3], payload)))
    except Exception as exc:
        print(type(exc).__name__, file=sys.stderr)
        sys.exit(1)
