"""Prepare the reviewed revision only. Never run the plugin's installer."""
from pathlib import Path
import re
import sys

source = Path(sys.argv[1])
dest = Path(sys.argv[2])
def replace(original, old, new):
    assert original.count(old) == 1, old
    return original.replace(old, new)

requirements = (source / "requirements.txt").read_text()
for package, version, digest in [
    ("certifi", "2026.11.20", "7422df25243767b9877031a2248cb14d09ddac9beee846f4cef3d5c9191d488f"),
    ("urllib3", "2.8.1", "12e17a1ecf5a4b92c85b50e43c624b039033bf0ffadb98f77cd8e53fa57b0435")
]:
    requirements, count = re.subn(r"^" + package + r"==[^\n]+\n(?:    --hash=[^\n]+\n)+",
        f"{package}=={version} --hash=sha256:{digest}\n", requirements, flags=re.MULTILINE)
    assert count == 1
(dest / "requirements.txt").write_text(requirements)
backend = (source / "backend/backend.py").read_text()
backend = replace(backend, '".config/omarchy-yandex-music"', '".config/hoshira/yandex-music"')
backend = replace(backend, 'SOCKET = RUNTIME / "omarchy-yandex-music.sock"', 'RUNTIME = RUNTIME / "hoshira-yandex-music"\nSOCKET = RUNTIME / "omarchy-yandex-music.sock"')
# No requests to the external lyrics service with listening metadata.
backend = replace(backend, "candidate = self._fetch_lrclib_synced(track, load)", "candidate = None")
backend = replace(backend, '"autoResume": True,', '"autoResume": False,')
(dest / "backend.py").write_text(backend)
cache = (source / "backend/audio_cache.py").read_text()
cache = replace(cache, 'base / "omarchy-yandex-music" / "audio"', 'base / "hoshira" / "yandex-music" / "audio"')
(dest / "audio_cache.py").write_text(cache)
for name in ["LICENSE","backend/features.py"]:
    (dest / Path(name).name).write_bytes((source / name).read_bytes())
