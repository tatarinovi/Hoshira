"""Check the Python catalogue and both ways of launching the bundled language helper."""
import ast
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
LANGUAGES = ROOT / "src/languages.py"
CATALOGUE = (ROOT / "ui/i18n/ru/services.json").read_text(encoding="utf-8")
TEXT = json.loads(CATALOGUE)


class ServiceStrings(unittest.TestCase):
    def test_keys(self):
        used = set()
        for path in [LANGUAGES, *(ROOT / "ui/services").glob("*.py")]:
            for node in ast.walk(ast.parse(path.read_text(encoding="utf-8"))):
                if isinstance(node, ast.Constant) and isinstance(node.value, str):
                    self.assertNotRegex(node.value, r"[А-Яа-яёЁ]", f"{path.name}:{node.lineno}")
                if isinstance(node, ast.Subscript) and isinstance(node.value, ast.Name) and node.value.id == "TEXT":
                    used.add(node.slice.value)
        self.assertEqual(used, set(TEXT))
        self.assertTrue(all(message.strip() for message in TEXT.values()))

    def test_workers_in_isolation(self):
        jobs = [
            ("ai_provider.py", {"op": "models", "ai": {"provider": "unknown"}}, "error", "ai.unknown_provider"),
            ("caldav_worker.py", {"url": "http://invalid/", "user": "guest"}, "error", "calendar.https_required"),
            ("naomi_chat.py", {"op": "open", "save": False}, "prompt", "naomi.default_prompt"),
        ]
        with tempfile.TemporaryDirectory() as home:
            env = dict(os.environ, HOME=home, XDG_STATE_HOME=home)
            for script, job, field, key in jobs:
                result = subprocess.run([sys.executable, "-I", ROOT / "ui/services" / script],
                                        cwd=home, env=env, text=True, input=json.dumps(job) + "\n",
                                        capture_output=True, check=True, timeout=10)
                self.assertEqual(json.loads(result.stdout)[field], TEXT[key])

    def test_language_helper(self):
        with tempfile.TemporaryDirectory() as home:
            env = dict(os.environ, HOME=home, XDG_DATA_HOME=home)
            for source in ([LANGUAGES], ["-c", LANGUAGES.read_text(encoding="utf-8"), CATALOGUE]):
                result = subprocess.run([sys.executable, "-I", *source, "models", "list"],
                                        cwd=home, env=env, text=True, capture_output=True, check=True)
                titles = {row["id"]: row["title"] for row in json.loads(result.stdout)["models"]}
                self.assertEqual(titles["en_ru"], TEXT["languages.english_russian"])
                self.assertEqual(titles["rus"], TEXT["languages.russian"])


if __name__ == "__main__":
    unittest.main()
