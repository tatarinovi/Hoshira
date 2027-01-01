"""One local segmentation + depth job. Adapted from Yami 4.0.1 cutout.rs (LICENSES/Yami-MIT.txt)."""
import argparse
import fcntl
import hashlib
import json
import os
import re
import runpy
from pathlib import Path
import sys
import tempfile

WEIGHTS = {
    "birefnet-lite-fp16.onnx": "d39b897ceb16ae654c1731f3dba0cf9b368d9cae74b5a57459b455cc8bfec402",
    "da2-small-q8.onnx": "fcf51f1b230362b28690bb9d1809bf0431f29cad20534e3f589bd7285547f20d",
}


# Keep the original profile order and revision so existing layers remain usable.
PROFILES = {
    "light": {
        "u2netp.onnx": "309c8469258dda742793dce0ebea8e6dd393174f89934733ecc8b14c76f4ddd8",
        "da2-small-q8.onnx": WEIGHTS["da2-small-q8.onnx"],
    },
    "balanced": WEIGHTS,
    "high": {
        "birefnet-lite.onnx": "5600024376f572a557870a5eb0afb1e5961636bef4e1e22132025467d0f03333",
        "da3-small/model.onnx": "396008798244a074297fd88e450433b1357fc687f534939375c804ded86e7b2a",
        "da3-small/model.onnx_data": "802bb24741e67f5bb2b369fc64d40afe11439cc895d676d658d65cfb75c9860f",
    },
}


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def _key(content_hash, profile):
    version = profile + "-v1:" + "".join(PROFILES[profile].values())
    return hashlib.sha256((version + content_hash).encode()).hexdigest()


def key(path, profile="balanced"):
    return _key(digest(path), profile)


def profile_for(source, token):
    content_hash = digest(source)
    return next((p for p in PROFILES if _key(content_hash, p) == token), "")


def lookup_info(source, root, token):
    if not re.fullmatch("[a-f0-9]{64}", token):
        raise ValueError("invalid token")
    dst = root / token
    if not (dst / "front.png").is_file():
        raise ValueError("layer missing")
    manual = (dst / "manual.json").is_file()
    parent = token
    if manual:
        helper = runpy.run_path(str(Path(__file__).with_name("mask_worker.py")))
        if not helper["manual_valid"](source, dst):
            raise ValueError("invalid manual layer")
        parent = helper["manual_parent"](dst)
    profile = profile_for(source, parent)
    if not profile:
        raise ValueError("wallpaper changed")
    return dict(token=token, profile=profile, manual=manual)


def predict(image, model, size, segmentation, provider):
    import numpy as np
    import onnxruntime as ort
    from PIL import Image
    if provider not in ort.get_available_providers():
        raise RuntimeError("provider")
    opts = ort.SessionOptions()
    opts.enable_cpu_mem_arena = False
    opts.enable_mem_pattern = False
    opts.intra_op_num_threads = 3
    opts.inter_op_num_threads = 1
    opts.log_severity_level = 3
    session = ort.InferenceSession(str(model), opts, providers=[provider])
    if provider not in session.get_providers():
        raise RuntimeError("provider")
    inp = session.get_inputs()[0]
    rgb = np.asarray(image.resize(size, Image.Resampling.BILINEAR), dtype=np.float32) / 255
    rgb -= np.array([.485, .456, .406], dtype=np.float32)
    rgb /= np.array([.229, .224, .225], dtype=np.float32)
    dtype = np.float16 if inp.type == "tensor(float16)" else np.float32
    tensor = np.ascontiguousarray(rgb.transpose(2, 0, 1)[None], dtype=dtype)
    if len(inp.shape) == 5:
        tensor = tensor[:, None]  # DA3 has one extra view axis.
    out = session.run([session.get_outputs()[0].name], {inp.name: tensor})[0]
    plane = out.squeeze().astype(np.float32)
    if plane.ndim != 2 or not np.isfinite(plane).all():
        raise ValueError("invalid model output")
    if segmentation and model.name != "u2netp.onnx":
        plane = 1 / (1 + np.exp(-np.clip(plane, -60, 60)))
    else:
        # U²-NetP already returns probabilities. DA3 estimates distance,
        # so invert it before normalising to the same convention as DA2.
        if model.parent.name == "da3-small":
            plane = 1 / np.maximum(plane, 1e-3)
        plane = (plane - plane.min()) / max(float(np.ptp(plane)), 1e-6)
    return Image.fromarray(np.rint(plane * 255).astype(np.uint8))


def from_depth(depth):
    # Otsu split and a smooth 20-step ramp, as in cutout::depth_mask.
    import numpy as np
    from PIL import Image
    hist = np.bincount(np.asarray(depth).ravel(), minlength=256).astype(float)
    n = hist.cumsum()
    total = (hist * np.arange(256)).cumsum()
    score = (total * n[-1] - total[-1] * n)**2 / np.maximum(n * (n[-1] - n), 1)
    ramp = np.clip((np.asarray(depth, dtype=float) - score.argmax() + 10) / 20, 0, 1)
    return Image.fromarray(np.rint(255 * ramp * ramp * (3 - 2 * ramp)).astype(np.uint8))


def usable(mask):
    import numpy as np
    return .015 < (np.asarray(mask) >= 128).mean() < .94


def render(source, models, dst, provider, profile="balanced"):
    from PIL import Image, ImageOps
    weights = PROFILES[profile]
    for name, expected in weights.items():
        if digest(models / name) != expected:
            raise ValueError("unexpected model")
    with Image.open(source) as original:
        w, h = original.size
        if w * h > 40000000 or max(w,h) > 5 * min(w,h) or getattr(original, "is_animated", False):
            raise ValueError("unsupported dimensions")
        image = ImageOps.exif_transpose(original).convert("RGB")
    w, h = image.size
    seg, depth, *_ = weights
    side = 320 if profile == "light" else 1024
    mask = predict(image, models / seg, (side, side), True, provider)
    units = 36 if profile == "high" else 28
    dims = tuple(round(units * d / min(w, h)) * 14 for d in (w, h))
    field = predict(image, models / depth, dims, False, provider)
    if not usable(mask):
        mask = from_depth(field)
        if not usable(mask):
            raise ValueError("no subject")
    mask = mask.resize(image.size, Image.Resampling.BILINEAR)
    field.save(dst / "depth.png")
    mask.save(dst / "mask.png")
    image.putalpha(mask)
    image.save(dst / "front.png", compress_level=2)


def run(source, models, root, provider, lookup=False, profile="balanced"):
    if not source.is_file():
        raise ValueError("not a file")
    token = key(source, profile)
    dst = root / token
    if lookup:
        return token if (dst / "front.png").is_file() else ""
    root.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (root / "worker.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if not (dst / "front.png").is_file():
            with tempfile.TemporaryDirectory(dir=root) as tmp:
                render(source, models, Path(tmp), provider, profile)
                if key(source, profile) != token:
                    raise ValueError("wallpaper changed")
                os.rename(tmp, dst)
    return token


if __name__ == "__main__":
    os.umask(0o077)
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("models", type=Path)
    parser.add_argument("root", type=Path)
    parser.add_argument("--profile", choices=PROFILES, default="balanced")
    parser.add_argument("--token")
    parser.add_argument("--lookup", action="store_true")
    parser.add_argument("--provider", default="CPU", choices=("CPU", "CUDA", "ROCM"))
    args = parser.parse_args()
    try:
        if args.lookup and args.token is not None:
            print(json.dumps(lookup_info(args.source, args.root, args.token)))
        else:
            print(run(args.source, args.models, args.root, args.provider + "ExecutionProvider",
                      args.lookup, args.profile))
    except Exception as exc:
        print(type(exc).__name__, file=sys.stderr)
        sys.exit(1)
