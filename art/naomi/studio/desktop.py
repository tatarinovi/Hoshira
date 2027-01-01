"""Автономный прозрачный вид Наоми для рабочего стола, без интерфейса Studio."""

import argparse
import base64
import json
from pathlib import Path
import struct
from tempfile import NamedTemporaryFile

from preview import engine


HERE = Path(__file__).resolve().parent
PAGE = """<!doctype html>
<html lang="ru">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src blob: data:">
<title>Наоми</title>
<style>
html, body, canvas { margin:0; width:100%; height:100%; display:block; overflow:hidden; background:transparent }
</style>
<canvas></canvas>
<script>
"""


def assemble(dest, wardrobe):
    data = wardrobe.read_bytes()
    magic, version, size, n, kind = struct.unpack_from("<4sIII4s", data)
    if (magic, version, size, kind) != (b"glTF", 2, len(data), b"JSON"):
        raise ValueError("Ожидался гардероб Studio в формате GLB")
    model = json.loads(data[20:20+n])
    if len(model["skins"]) != 1 or any("uri" in obj for obj in model["buffers"] + model.get("images", [])):
        raise ValueError("Нужен автономный GLB с одним скелетом")
    groups = {"face", "base", "hair", "eclipse", "clips", "headphones", "ears", "nova",
              "lunaria", "afterglow", "basic"}
    if any(node.get("extras", {}).get("group") not in groups for node in model["nodes"] if "mesh" in node):
        raise ValueError("Неизвестная группа гардероба")
    if any(word in data[20:20+n] for word in (b"Detail.", b"08 Anatomy", b"Fit.")):
        raise ValueError("В гардероб попали служебные объекты")
    if len(model.get("images", [])) < 2:
        raise ValueError("Не хватает встроенных текстур трикотажа")
    if dest.resolve() == wardrobe.resolve():
        raise ValueError("Выберите отдельный файл HTML")
    scripts = ["behavior/headset.js", "behavior/behavior.js", "dialogue/dialogue.js",
               "wardrobe/wardrobe.js", "motion/grip.js", "motion/barefoot.js", "desktop.js"]
    # Не даём WebEngine прочитать частично записанную страницу при пересборке.
    with NamedTemporaryFile(dir=dest.parent, delete=False, mode="w", encoding="utf-8") as stream:
        temp = Path(stream.name)
        try:
            stream.write(PAGE + engine())
            for script in scripts:
                source = (HERE / script).read_text(encoding="utf-8")
                if script == "desktop.js":
                    source = source.replace("__WARDROBE__", base64.b64encode(data).decode("ascii"))
                stream.write("\n;\n" + source)
            stream.write("\n</script>\n</html>\n")
            stream.close()
            temp.replace(dest)
        finally:
            temp.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("html", type=Path)
    parser.add_argument("--wardrobe", type=Path, default=HERE / "output/Wardrobe.glb")
    args = parser.parse_args()
    assemble(args.html, args.wardrobe)
