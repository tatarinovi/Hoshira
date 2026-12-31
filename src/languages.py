"""Optional local language packs. Only an explicit install performs network I/O."""
import fcntl
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "hoshira"
OCR = ROOT / "tessdata"
BASE = ROOT / "translation"
ENGINE = BASE / "ct2-4.9.5-cp314"
# The binary runs this script with -c and passes the bundled catalogue as data.
# Direct -I invocation reads the same catalogue relative to this file.
TEXT = json.loads((Path(__file__).resolve().parents[1] / "ui/i18n/ru/services.json").read_text(encoding="utf-8")
                  if "__file__" in globals() else sys.argv.pop(1))
NAMES = {"rus": TEXT["languages.russian"], "eng": TEXT["languages.english"],
         "en_ru": TEXT["languages.english_russian"], "ru_en": TEXT["languages.russian_english"]}
FILES = {
    "rus": ("https://raw.githubusercontent.com/tesseract-ocr/tessdata_fast/87416418657359cb625c412a48b6e1d6d41c29bd/rus.traineddata",
        3861738, "e16e5e036cce1d9ec2b00063cf8b54472625b9e14d893a169e2b0dedeb4df225"),
    "eng": ("https://raw.githubusercontent.com/tesseract-ocr/tessdata_fast/87416418657359cb625c412a48b6e1d6d41c29bd/eng.traineddata",
        4113088, "7d4322bd2a7749724879683fc3912cb542f19906c83bcc1a52132556427170b2"),
    "en_ru": ("https://argos-net.com/v1/translate-en_ru-1_9.argosmodel",
        195746693, "591d743ae103752b88ffc38785c50421320f4eff93c8967e0d3d2e14d4e27811"),
    "ru_en": ("https://argos-net.com/v1/translate-ru_en-1_9.argosmodel",
        156239112, "e9ba8bf722d10a4a4c39f74289d5938fd47eac08dbe4ed0afd22d89445a5c3ac"),
    "ctranslate2": ("https://files.pythonhosted.org/packages/c6/92/0bc846ceaafc9e15df67ae0ada65cbb58ef8d1497a6d2de5105f09f3cf2e/ctranslate2-4.9.5-cp314-cp314-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl",
        30678103, "2640e70e1999e0e15d8565f34e597c19533c2ebe29cef8da503058d548702caf"),
    "sentencepiece": ("https://files.pythonhosted.org/packages/ad/b3/4269e1c4494b9a17ed6d11a072b3ae52786eac9084bb5c18cdfa9434b5a5/sentencepiece-0.2.3-cp314-cp314-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl",
        1716877, "22dce81a65b8a1819eef9fef4970d6581ea0cbde7f58fbbbb42521535eba15e2"),
}
WHEELS = ("ctranslate2", "sentencepiece")


def check(value, reason):
    if not value:
        raise ValueError(reason)


def runtime_error():
    if sys.implementation.cache_tag != "cpython-314" or os.uname().machine != "x86_64":
        return TEXT["languages.unsupported_runtime"]
    if not all(importlib.util.find_spec(m) for m in ("numpy", "yaml")):
        return TEXT["languages.missing_dependencies"]
    return ""


def target(key):
    return BASE / key if "_" in key else OCR / (key + ".traineddata")


def managed(key):
    dest = target(key)
    if dest.is_symlink():
        return False
    if "_" in key:
        return (dest / ".hoshira").is_file()
    if dest.is_file() and dest.stat().st_size == FILES[key][1]:
        with dest.open("rb") as data:
            return hashlib.file_digest(data, "sha256").hexdigest() == FILES[key][2]
    return False


def listing():
    rows = []
    ready = (ENGINE / ".hoshira").is_file()
    for key, title in NAMES.items():
        translation = "_" in key
        dest = target(key)
        owned = managed(key)
        installed = (owned and ready) if translation else dest.is_file() or (Path("/usr/share/tessdata") / dest.name).is_file()
        rows.append(dict(id=key, title=title, kind="translation" if translation else "ocr",
                         bytes=FILES[key][1], installed=installed, managed=owned))
    return dict(models=rows, runtime_bytes=0 if ready else sum(FILES[k][1] for k in WHEELS),
                runtime_error=runtime_error())


def fetch(key, path):
    url, size, digest = FILES[key]
    subprocess.run(["curl", "-q", "--fail", "--silent", "--proto", "=https", "--max-filesize", str(size),
                    "--max-time", "900", "--connect-timeout", "20", "-o", path, url], check=True)
    with path.open("rb") as src:
        check(path.stat().st_size == size and hashlib.file_digest(src, "sha256").hexdigest() == digest,
              TEXT["languages.checksum_failed"])


def populate(folder, key):
    archive = folder.parent / (key + ".zip")
    fetch(key, archive)
    with zipfile.ZipFile(archive) as z:
        if key in WHEELS:
            z.extractall(folder)
        else:
            for name in ("README.md", "metadata.json", "sentencepiece.model", "model/config.json",
                         "model/model.bin", "model/shared_vocabulary.json"):
                out = folder / name
                out.parent.mkdir(exist_ok=True, parents=True)
                with z.open(f"translate-{key}-1_9/{name}") as src, out.open("wb") as dst:
                    shutil.copyfileobj(src, dst)


def install(key, tmp):
    dest = target(key)
    if "_" in key:
        check(not runtime_error(), runtime_error())
        if not (ENGINE / ".hoshira").is_file():
            runtime = tmp / "engine"
            for lib in WHEELS:
                populate(runtime, lib)
            subprocess.run([sys.executable, "-IB", "-c",
                            "import sys; sys.path.insert(0,sys.argv[1]); import ctranslate2, sentencepiece",
                            runtime], check=True, timeout=25, stdout=subprocess.DEVNULL)
            (runtime / ".hoshira").touch()
            runtime.rename(ENGINE)
        if not managed(key):
            populate(tmp / key, key)
            (tmp / key / ".hoshira").touch()
            (tmp / key).rename(dest)
    else:
        data = tmp / "model"
        fetch(key, data)
        os.link(data, dest)
        # Tesseract needs a single directory for combined OCR.
        other = "eng" if key == "rus" else "rus"
        peer = Path("/usr/share/tessdata") / target(other).name
        if peer.is_file() and not os.path.lexists(target(other)):
            target(other).symlink_to(peer)


def change(action, key):
    check(key in NAMES, TEXT["languages.unsupported_model"])
    dest = target(key)
    dest.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (ROOT / ".language.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        if action == "install":
            check(not os.path.lexists(dest) or ("_" in key and managed(key)), TEXT["languages.path_taken"])
            with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
                install(key, Path(tmp))
        else:
            check(managed(key), TEXT["languages.unmanaged"])
            if "_" in key:
                shutil.rmtree(dest)
                if not any(managed(k) for k in ("en_ru", "ru_en")) and (ENGINE / ".hoshira").is_file():
                    shutil.rmtree(ENGINE)
            else:
                dest.unlink()
    return listing()


def translate(key):
    check(key in ("en_ru", "ru_en") and managed(key), TEXT["languages.pair_required"])
    text = sys.stdin.read(8001)
    check(text.strip() and len(text) <= 8000, TEXT["languages.text_length"])
    sys.path.insert(0, str(ENGINE))
    import ctranslate2
    import sentencepiece
    folder = target(key)
    tok = sentencepiece.SentencePieceProcessor(model_file=str(folder / "sentencepiece.model"))
    engine = ctranslate2.Translator(str(folder / "model"), device="cpu", compute_type="int8", intra_threads=2)
    lines = []
    for line in text.splitlines():
        pieces = []
        for phrase in re.split(r"(?<=[.!?])\s+", line.strip()):
            tokens = tok.encode(phrase, out_type=str)
            pieces.extend(tokens[i:i+160] for i in range(0, len(tokens), 160))
        translations = engine.translate_batch(pieces, beam_size=2, max_batch_size=8, max_decoding_length=320) if pieces else []
        lines.append(" ".join(tok.decode(r.hypotheses[0]) for r in translations))
    result = "\n".join(lines).strip()
    check(result, TEXT["languages.empty_result"])
    return dict(text=result)


def main(args):
    check(ROOT.is_absolute(), TEXT["languages.data_home_absolute"])
    if args == ["models", "list"]:
        return listing()
    if len(args) == 3 and args[0] == "models" and args[1] in ("install", "remove"):
        return change(*args[1:])
    if len(args) == 2 and args[0] == "translate":
        return translate(args[1])
    raise ValueError("models list | models install/remove ID | translate en_ru/ru_en")


if __name__ == "__main__":
    os.umask(0o077)
    try:
        print(json.dumps(dict(v=1, ok=True, **main(sys.argv[1:]))))
    except Exception as exc:
        message = str(exc) if isinstance(exc, ValueError) else TEXT["languages.operation_failed"]
        if isinstance(exc, subprocess.CalledProcessError) and exc.cmd[0] == "curl":
            message = TEXT["languages.download_failed"]
        print(json.dumps(dict(v=1, ok=False, error=dict(code="language", message=message))))
        sys.exit(1)
