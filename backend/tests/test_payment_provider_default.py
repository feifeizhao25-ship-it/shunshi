import os
from pathlib import Path

from app.services.payment_gateway import get_payment_gateway

ROOT = Path(__file__).resolve().parents[2]


def test_gateway_stays_closed_when_provider_is_unset(monkeypatch):
    monkeypatch.delenv("PAYMENT_PROVIDER", raising=False)
    assert os.environ.get("PAYMENT_PROVIDER", "") == ""
    assert get_payment_gateway() is None


def test_domestic_apps_do_not_depend_on_the_stripe_package():
    for name in ("android-cn", "ios-cn"):
        text = (ROOT / name / "pubspec.yaml").read_text(encoding="utf-8")
        assert "stripe" not in text.lower()
