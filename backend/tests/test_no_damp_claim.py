"""B2-D4-SS-12-2: sentences people can be shown from these modules must not say 祛湿.

The UI gate already rejects that word. This locks the solar-term, skill, weather,
today, widget, journal, and chat fallback copy. Other old modules are not rewritten.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FILES = (
    "app/router/solar_terms.py",
    "app/skills/core_skills.py",
    "app/router/weather_wellness.py",
    "app/router/today_plan.py",
    "app/router/widget.py",
    "app/router/journal.py",
    "app/router/chat.py",
)


def test_shown_copy_does_not_say_qu_shi():
    hits = [rel for rel in FILES if "祛湿" in (ROOT / rel).read_text(encoding="utf-8")]
    assert hits == []
