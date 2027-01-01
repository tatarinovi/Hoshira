"""Проверка автономной выборки для установленного UI. Обновление с --write."""
import json
from pathlib import Path
import sys

source = json.loads(Path("art/naomi/dialogue/naomi-dialogue-ru.json").read_text())
assert source["version"] == 1 and source["initiative"]["globalCooldown"] == 300
selected = {}
for scenario in source["scenarios"]:
    for event in scenario["events"]:
        if event["id"] in ("head.stroked", "outfit.changed"):
            lines = [dict(id=x["id"], text=x["text"], periods=x["periods"],
                          cooldown=x["cooldown"], weight=x["weight"])
                     for x in event["lines"] if "neutral" in x["states"]]
            selected[event["id"]] = dict(cooldown=scenario["cooldown"],
                                         probability=event["probability"], lines=lines)
assert len(selected) == 2
output = Path("ui/i18n/ru/NaomiLines.js")
data = "// tests/naomi-lines.py --write\nvar events = " + json.dumps(selected, ensure_ascii=False, indent=2) + ";\n"
if "--write" in sys.argv:
    output.write_text(data)
assert data == output.read_text()
