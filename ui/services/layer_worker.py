"""One local balanced job. Adapted from Yami 4.0.1 cutout.rs (LICENSES/Yami-MIT.txt)."""
import argparse
import fcntl
import hashlib
import os
from pathlib import Path
import sys
import tempfile

WEIGHTS = {
    "birefnet-lite-fp16.onnx": "d39b897ceb16ae654c1731f3dba0cf9b368d9cae74b5a57459b455cc8bfec402",
    "da2-small-q8.onnx": "fcf51f1b230362b28690bb9d1809bf0431f29cad20534e3f589bd7285547f20d",
}


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def key(path):
    version = "balanced-v1:" + "".join(WEIGHTS.values())
    return hashlib.sha256((version + digest(path)).encode()).hexdigest()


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
    out = session.run([session.get_outputs()[0].name], {inp.name: tensor})[0]
    plane = out.squeeze().astype(np.float32)
    if plane.ndim != 2 or not np.isfinite(plane).all():
        raise ValueError("invalid model output")
    if segmentation:
        plane = 1 / (1 + np.exp(-np.clip(plane, -60, 60)))
    else:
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


def render(source, models, dst, provider):
    from PIL import Image, ImageOps
    for name, expected in WEIGHTS.items():
        if digest(models / name) != expected:
            raise ValueError("unexpected model")
    with Image.open(source) as original:
        w, h = original.size
        if w * h > 40000000 or max(w,h) > 5 * min(w,h) or getattr(original, "is_animated", False):
            raise ValueError("unsupported dimensions")
        image = ImageOps.exif_transpose(original).convert("RGB")
    w, h = image.size
    seg, depth = WEIGHTS
    mask = predict(image, models / seg, (1024,1024), True, provider)
    dims = tuple(round(28 * d / min(w,h)) * 14 for d in (w,h))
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


def run(source, models, root, provider, lookup=False):
    if not source.is_file():
        raise ValueError("not a file")
    token = key(source)
    dst = root / token
    if lookup:
        return token if (dst / "front.png").is_file() else ""
    root.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (root / "worker.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if not (dst / "front.png").is_file():
            with tempfile.TemporaryDirectory(dir=root) as tmp:
                render(source, models, Path(tmp), provider)
                if key(source) != token:
                    raise ValueError("wallpaper changed")
                os.rename(tmp, dst)
    return token


if __name__ == "__main__":
    os.umask(0o077)
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("models", type=Path)
    parser.add_argument("root", type=Path)
    parser.add_argument("--lookup", action="store_true")
    parser.add_argument("--provider", default="CPU", choices=("CPU", "CUDA", "ROCM"))
    args = parser.parse_args()
    try:
        print(run(args.source, args.models, args.root, args.provider + "ExecutionProvider", args.lookup))
    except Exception as exc:
        print(type(exc).__name__, file=sys.stderr)
        sys.exit(1)
