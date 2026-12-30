"""Автономная проверка каталога. Не выводить тексты, даже при ошибке."""

import json
from pathlib import Path
import re


CATALOG = Path(__file__).with_name("naomi-dialogue-ru.json")
STATES = {"neutral", "affection", "distant"}
PERIODS = {"morning": 6, "day": 11, "evening": 18, "night": 23}
CLIPS = {"Standing.Idle", "Weight.Shift", "Stretch", "Yawn", "Bored",
         "Turn.90", "Petting", "Music.Nod"}
BLOCKERS = {"dnd", "fullscreen", "gameQuiet", "hidden", "locked", "private",
            "dialogue", "unknownSafety"}

# У каждого перехода есть ровно один разрешённый источник.
EVENTS = {
    "greeting": {"session": "session.started"},
    "terminal": {"desktop": "terminal.opened", "opt_in": "terminal.active"},
    "command": {"opt_in": "command.succeeded command.failed command.cancelled"},
    "build": {"opt_in": "build.started build.succeeded build.failed"},
    "development": {"opt_in": "git.committed git.pushed tests.passed tests.failed"},
    "download": {"opt_in": "download.started download.completed"},
    "assistant": {"desktop": "codex.opened", "assistant": "opencode.opened",
                  "opt_in": "ai.completed"},
    "applications": {"desktop": "blender.opened editor.opened files.opened"},
    "music": {"media": "music.playing music.changed music.paused"},
    "gaming": {"opt_in": "game.started game.ended"},
    "work_break": {"idle": "work.extended break.returned"},
    "desktop": {"desktop": "desktop.empty", "idle": "desktop.idle"},
    "daytime": {"clock": "time.morning time.day time.evening time.night"},
    "appearance": {"tokens": "theme.light theme.dark accent.changed"},
    "wardrobe": {"preferences": "outfit.changed accessory.changed"},
    "petting": {"stroke": "head.stroked"},
    "navigation": {"desktop": "workspace.changed output.focused"},
    "load": {"cpu": "cpu.high cpu.recovered"},
    "spontaneous": {"local": "aside.ready"},
    "farewell": {"session": "session.ending"},
}


def require(condition, location):
    if not condition:
        raise SystemExit(f"Ошибка каталога — {location}")


def unique_keys(pairs):
    result = dict(pairs)
    require(len(result) == len(pairs), "повтор ключа JSON")
    return result


def positive(value, minimum=1):
    return type(value) is int and value >= minimum


def subset(values, allowed):
    return isinstance(values, list) and len(values) == len(set(values)) and set() < set(values) <= allowed


def check_header(data):
    require(data["format"] == "naomi-dialogue" and data["version"] == 1
            and data["locale"] == "ru-RU" and data["timeUnit"] == "seconds", "формат")
    policy = data["initiative"]
    require(positive(policy["globalCooldown"], 300) and policy["queue"] is False
            and policy["requireConfirmed"] is True and policy["activeDialogue"] == "exempt"
            and set(policy["blockWhen"]) == BLOCKERS and positive(policy["recentLines"])
            and positive(policy["recentWindow"]), "initiative")
    phases = data["relationship"]
    require(phases["phaseToState"] == ["distant"] * 3 + ["neutral"] * 5 + ["affection"] * 3
            and phases["initialPhase"] == 5 and phases["maxStepsPerInteraction"] == 1
            and positive(phases["recoveryInterval"]), "relationship")
    thresholds = phases["signalsPerStep"]
    require(set(thresholds) == {"bright", "steady", "subdued"}
            and all(positive(t[k], 2) for t in thresholds.values() for k in ("positive", "negative")),
            "signalsPerStep")
    require(data["periods"] == PERIODS, "periods")
    require(set(data["emotions"].values()) <= {"idle", "pleased", "thinking", "curious", "sleepy", "music"},
            "emotions")


def validate(data):
    check_header(data)
    ids, texts, scenarios = set(), set(), set()
    events = 0
    for scenario in data["scenarios"]:
        name = scenario["id"]
        require(name in EVENTS and name not in scenarios, "scenarios.id")
        scenarios.add(name)
        require(positive(scenario["cooldown"], 300), name + ".cooldown")
        expected = {key: src for src, keys in EVENTS[name].items() for key in keys.split()}
        counts = dict.fromkeys(STATES, 0)
        start = len(ids)
        for event in scenario["events"]:
            key = event["id"]
            require(key in expected and expected.pop(key) == event["source"], name + ".events")
            events += 1
            p = event["probability"]
            require(type(p) in (float, int) and 0 < p <= 1, key + ".probability")
            times = {key.split(".")[1]} if name == "daytime" else set(PERIODS)
            needed = {(s, t) for s in STATES for t in times}
            for i, line in enumerate(event["lines"], 1):
                pos = f"{key}[{i}]"
                require(set(line) == {"id", "states", "periods", "emotion", "animation",
                                      "weight", "cooldown", "text"}, pos + ".fields")
                uid = line["id"]
                require(re.fullmatch(re.escape(key) + r"\.[0-9]{2}", uid) and uid not in ids, pos + ".id")
                ids.add(uid)
                body = line["text"]
                normalized = "".join(c for c in body.casefold().replace("ё", "е") if c.isalnum())
                require(0 < len(body) <= 80 and body == " ".join(body.split())
                        and re.search("[а-я]", normalized) and not re.search(r"[{}<>$]", body)
                        and normalized not in texts, pos + ".text")
                texts.add(normalized)
                require(line["emotion"] in data["emotions"] and line["animation"] in CLIPS, pos + ".tags")
                if line["animation"] == "Petting":
                    require(key == "head.stroked", pos + ".animation")
                if line["animation"] == "Music.Nod":
                    require(key in {"music.playing", "music.changed"}, pos + ".animation")
                require(positive(line["weight"]) and positive(line["cooldown"], 300), pos + ".timing")
                require(subset(line["states"], STATES) and subset(line["periods"], times), pos + ".scope")
                for state in line["states"]:
                    counts[state] += 1
                    needed.difference_update((state, t) for t in line["periods"])
            require(not needed, key + ".coverage")
        require(not expected and len(ids) - start == 24 and set(counts.values()) == {8}, name + ".coverage")
    require(scenarios == EVENTS.keys(), "scenarios")
    print(f"Проверено сценариев — {len(scenarios)}, событий — {events}, уникальных реплик — {len(texts)}.")


if __name__ == "__main__":
    try:
        validate(json.loads(CATALOG.read_text(encoding="utf-8"), object_pairs_hook=unique_keys))
    except (KeyError, TypeError, ValueError, AttributeError, OSError):
        raise SystemExit("Не удалось прочитать каталог или нарушена структура данных.") from None
