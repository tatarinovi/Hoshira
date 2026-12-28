"""Download pinned, non-executable Hugging Face assets to a private directory."""
import concurrent.futures
import hashlib
import json
from pathlib import Path
import subprocess

REVISIONS = {
    "layerdiff": ("seethroughv0.0.2_layerdiff3d", "4477e6ce529bc6a141732e1a55a4932176db3b89"),
    "depth": ("seethroughv0.0.1_marigold", "4f4ffc46050b6feb764b628859968a26e76e6b6a"),
}


def get(url, target, resume=False):
    options = ["-C", "-"] if resume else []
    # curl retries transient HTTP failures. An interrupted TLS stream needs
    # a new process to calculate a new Range from the partial file.
    for attempt in range(3):
        result = subprocess.run(["curl", "-q", "--proto", "=https", "-fsSL", "--retry", "3",
                                 "--connect-timeout", "15", "--speed-time", "60",
                                 "--speed-limit", "3000", *options, "-o", str(target), url])
        if result.returncode not in (18, 28, 56) or attempt == 2:
            result.check_returncode()
            return


def files():
    for folder, (name, revision) in REVISIONS.items():
        repo = "layerdifforg/" + name
        url = f"https://huggingface.co/api/models/{repo}/revision/{revision}?blobs=true"
        metadata = Path("logs", name + ".json")
        if not metadata.is_file():
            staging = metadata.with_suffix(".part")
            get(url, staging)
            staging.replace(metadata)
        info = json.loads(metadata.read_text())
        if info["sha"] != revision or info["id"] != repo:
            raise ValueError("Unexpected revision in " + str(metadata))
        for entry in info["siblings"]:
            filename = entry["rfilename"]
            path = Path(filename)
            if path.suffix not in (".txt", ".md", ".json", ".safetensors") and filename not in ("LICENSE", "NOTICE"):
                continue
            digest = entry.get("lfs", {}).get("sha256")
            if path.is_absolute() or ".." in path.parts or (path.suffix == ".safetensors" and not digest):
                raise ValueError("Unexpected asset " + filename)
            yield (f"https://huggingface.co/{repo}/resolve/{revision}/{filename}",
                   Path("models", folder, filename), entry["size"], digest)


def download(item):
    url, path, size, digest = item
    path.parent.mkdir(exist_ok=True, parents=True)
    tmp = path if path.is_file() else path.with_name(path.name + ".part")
    if not tmp.is_file() or tmp.stat().st_size != size:
        get(url, tmp, resume=True)
    if tmp.stat().st_size != size:
        raise ValueError("Unexpected size for " + str(tmp))
    if digest:
        with tmp.open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
                raise ValueError("SHA-256 mismatch for " + str(tmp))
    tmp.replace(path)
    print("OK", path, size, flush=True)


if __name__ == "__main__":
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as workers:
        assets = sorted(files(), key=lambda row: -row[2])
        list(workers.map(download, assets))
    print("Verified", len(assets), "files")
