"""Check direct translation lookups and the Russian source catalogue."""
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
UI = ROOT / "ui"
I18N = UI / "i18n"
CALL = re.compile(r'Tr\.(t|count)\("([A-Za-z0-9_.]+)"')
# These are key events and search normalization, independent of the display language.
INPUT = re.compile(r'(?:Qt\.Key_\w+,|\.toLowerCase\(\) === |/ё/g, ?)"[а-яё]"')


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Повтор ключа {key}")
        result[key] = value
    return result


class Catalog(unittest.TestCase):
    def test_core_messages(self):
        for path in [*(ROOT / "src").rglob("*.rs"), ROOT / "integrations/biri/magnifier.rs"]:
            if "i18n" in path.parts or path.stem.endswith("tests"):
                continue
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if line.strip() in ("#[cfg(test)]", "#[test]"):
                    break
                self.assertNotRegex(line.split("//", 1)[0], r"[А-Яа-яЁё]", f"{path.relative_to(ROOT)}:{number}")

    def test_services_catalog(self):
        json.loads((I18N / "ru/services.json").read_text(encoding="utf-8"), object_pairs_hook=unique)

    def test_messages(self):
        source = (I18N / "ru/ui.js").read_text(encoding="utf-8")
        data = source.split("var messages = ", 1)[1].strip().removesuffix(";")
        messages = json.loads(data, object_pairs_hook=unique)
        used = set()
        for path in [*UI.rglob("*.qml"), *UI.rglob("*.js"), ROOT / "integrations/sddm/Main.qml"]:
            if I18N in path.parents:
                continue
            text = path.read_text(encoding="utf-8")
            for number, line in enumerate(text.splitlines(), 1):
                if line.lstrip().startswith("//"):
                    continue
                location = f"{path.relative_to(ROOT)}:{number}"
                # Skip regular expressions, but catch untranslated literals in object models too.
                self.assertNotRegex(INPUT.sub("", line), r'''["'`][^"'\n`]*[А-Яа-яЁё][^"'\n`]*["'`]''', location)
                for method, key in CALL.findall(line):
                    variants = [key] if method == "t" else [f"{key}.{form}" for form in ("one", "few", "many")]
                    for variant in variants:
                        self.assertIn(variant, messages, location)
                        if method == "count":
                            self.assertIn("%n", messages[variant], location)
                        used.add(variant)
        self.assertEqual(set(messages) - used, set())
        for key, value in messages.items():
            self.assertTrue(value.strip(), key)


if __name__ == "__main__":
    unittest.main()
