"""REQ-D4S-20: unverified per-user and vision caps stay closed until configured."""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _load():
    path = ROOT / "backend/app/llm/cost_cap.py"
    spec = importlib.util.spec_from_file_location("cost_cap_unset", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_unset_user_and_vision_caps_block_spend():
    cap = _load()
    env = {}
    assert cap.user_daily_cap_cny(env) == 0
    assert cap.vision_user_daily_cap_cny(env) == 0
    assert cap.vision_product_daily_cap_cny(env) == 0
    assert cap.would_exceed("user:anon", 0.01, cap.user_daily_cap_cny(env)) is True
    assert cap.product_daily_cap_cny(env) > 0


def test_explicit_cap_is_the_configured_value():
    cap = _load()
    env = {"SHUNSHI_USER_DAILY_CAP_CNY": "2.5"}
    assert cap.user_daily_cap_cny(env) == 2.5
    assert cap.would_exceed("user:anon", 0.01, cap.user_daily_cap_cny(env)) is False
