"""Проверка автономной выборки для установленного UI. Обновление с --write."""
import json
from pathlib import Path
import sys

source = json.loads(Path("art/naomi/dialogue/naomi-dialogue-ru.json").read_text())
assert source["version"] == 1 and source["initiative"]["globalCooldown"] == 300
reactive = {"head.stroked", "outfit.changed", "accessory.changed"}
initiative = {"aside.ready", *("time." + name for name in source["periods"])}
selected = {}
neutral = {}
for scenario in source["scenarios"]:
    for event in scenario["events"]:
        key = event["id"]
        lines = [dict(id=x["id"], text=x["text"], periods=x["periods"],
                      cooldown=x["cooldown"], weight=x["weight"])
                 for x in event["lines"] if "neutral" in x["states"]]
        neutral.update((x["id"], x) for x in lines)
        if key in reactive:
            selected[key] = dict(reactive=True, lines=lines)
        elif key in initiative:
            selected[key] = dict(reactive=False, scenario=scenario["id"], cooldown=scenario["cooldown"],
                                 probability=event["probability"], lines=lines)
assert set(selected) == reactive | initiative
# Для переноса берём строки, подходящие и для перемещения на одном экране.
selected["carry.started"] = dict(reactive=True, lines=[neutral["workspace.changed.03"], neutral["aside.ready.01"]])
for event in selected.values():
    if event["reactive"]:
        for period in source["periods"]:
            assert sum(period in line["periods"] for line in event["lines"]) >= 2
output = Path("ui/i18n/ru/NaomiLines.js")
data = "// tests/naomi-lines.py --write\nvar events = " + json.dumps(selected, ensure_ascii=False, indent=2) + ";\n"
if "--write" in sys.argv:
    output.write_text(data)
assert data == output.read_text()
