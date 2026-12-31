"""Shared strings for the isolated service processes."""
import json
from pathlib import Path

CATALOGUE = Path(__file__).resolve().parents[1] / "i18n/ru/services.json"
TEXT = json.loads(CATALOGUE.read_text(encoding="utf-8"))
