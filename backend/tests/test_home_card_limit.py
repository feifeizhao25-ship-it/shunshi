"""REQ-D3-02: the home board already takes ``limit`` (default 4). The return used to ignore it."""
import importlib.util
import sys
import types
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BACKEND = ROOT / "backend"


def _load_personal_home():
    app = types.ModuleType("app")
    app.__path__ = [str(BACKEND / "app")]
    services = types.ModuleType("app.services")
    services.__path__ = [str(BACKEND / "app" / "services")]
    safety = types.ModuleType("app.safety")
    safety.__path__ = [str(BACKEND / "app" / "safety")]
    sys.modules.setdefault("app", app)
    sys.modules.setdefault("app.services", services)
    sys.modules.setdefault("app.safety", safety)
    spec = importlib.util.spec_from_file_location(
        "app.services.personal_home",
        BACKEND / "app" / "services" / "personal_home.py",
    )
    module = importlib.util.module_from_spec(spec)
    sys.modules["app.services.personal_home"] = module
    spec.loader.exec_module(module)
    return module


def test_compose_returns_at_most_the_limit():
    ph = _load_personal_home()
    profile = ph.Profile(
        lang="zh",
        goals=frozenset(["sleep", "food", "exercise"]),
        support_time="evening",
        season="winter",
        constitution="阳虚",
        zone="华北",
        membership_tier="yiyang",
        recent_mood="low",
        recent_checkin=True,
        age_group="senior",
        enabled=True,
    )
    board = ph.compose(
        profile,
        ph.Activity(),
        "user-a",
        datetime(2026, 1, 10, 21, 0),
        "weekday",
        extra_cards=[
            {"id": "term", "title": "节气", "basis": "solar_term"},
            {"id": "region", "title": "地区", "basis": "region"},
        ],
        limit=4,
    )
    assert len(board["cards"]) <= 4
    assert board["cards"]
