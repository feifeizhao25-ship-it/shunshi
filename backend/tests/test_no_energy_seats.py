"""REQ-R5X-5: this repo's plans do not publish the energy seat schedule."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_global_plans_skip_anything_except_shunshi_tiers():
    text = (ROOT / "backend/app/router/subscription.py").read_text(encoding="utf-8")
    assert 'if pid not in {"free", "premium", "family"}:' in text
    registry = json.loads((ROOT / "backend/app/entitlements_registry.json").read_text(encoding="utf-8"))
    assert registry["product"] == "shunshi"
    blob = "\n".join(
        [
            text,
            (ROOT / "backend/app/seasons_plans.py").read_text(encoding="utf-8"),
            (ROOT / "backend/app/entitlements_registry.json").read_text(encoding="utf-8"),
        ]
    )
    assert "1/1/3/10/10" not in blob
