"""B2-M6-5: a goal card shown on an earlier day does not fill the board again while another one can.

2027 public holidays are not invented here. The holiday file stays on the years already recorded.
"""
import json
from datetime import date, datetime
from pathlib import Path

from app.services import personal_home as ph

ROOT = Path(__file__).resolve().parents[1]
HOLIDAYS = ROOT / "app" / "data" / "cn_holidays.json"


def _sleep_ids(day: date, seen):
    profile = ph.Profile(lang="zh", goals=frozenset(["sleep"]), support_time="evening", season="winter", enabled=True)
    board = ph.compose(
        profile,
        ph.Activity(seen=seen),
        "user-a",
        datetime(day.year, day.month, day.day, 21, 0),
        "weekday",
    )
    return [card["id"] for card in board["cards"] if set(ph.BY_ID[card["id"]]["goals"]) & {"sleep"}]


def test_goal_card_does_not_repeat_inside_three_days():
    seen = []
    shown = []
    for offset in range(6):
        day = date(2026, 1, 10 + offset)
        ids = _sleep_ids(day, seen)
        assert ids, offset
        shown.append(ids[0])
        seen = seen + [(card_id, day) for card_id in ids]
    for index, card_id in enumerate(shown):
        earlier = set(shown[max(0, index - 3) : index])
        assert card_id not in earlier


def test_same_day_refresh_keeps_the_goal_card():
    day = date(2026, 1, 10)
    first = _sleep_ids(day, [])
    again = _sleep_ids(day, [(card_id, day) for card_id in first])
    assert first == again and first


def test_only_goal_card_can_remain_when_nothing_else_matches():
    only = {
        "id": "only_sleep",
        "category": "sleep",
        "goals": ("sleep",),
        "times": ("evening",),
        "seasons": (),
        "day": None,
    }
    scored = [(1.0, only, [])]
    profile = ph.Profile(goals=frozenset(["sleep"]))
    seen = [("only_sleep", date(2026, 1, 9))]
    kept = ph.without_recent_goal_cards(scored, profile, ph.Activity(seen=seen), date(2026, 1, 10))
    assert kept == scored


def test_holiday_file_does_not_invent_2027():
    payload = json.loads(HOLIDAYS.read_text(encoding="utf-8"))
    assert set(payload["years"]) == {"2026"}
