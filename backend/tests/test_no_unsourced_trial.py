"""REQ-R5-2: paid plans do not promise a free-trial length that has no source."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_trial_days_are_zero_and_prices_stay():
    text = (ROOT / "backend/app/seasons_plans.py").read_text(encoding="utf-8")
    assert '"trial_days": 7' not in text
    assert '"trial_days": 14' not in text
    assert text.count('"trial_days": 0') == 3
    assert "79.99" in text
    assert "159.99" in text


def test_ui_does_not_promise_a_free_trial_length():
    needles = ("7天免费", "7-day free trial", "7dayFree")
    paths = [
        "android-cn/lib/presentation/pages/home/widgets/premium_teaser.dart",
        "ios-cn/lib/presentation/pages/home/widgets/premium_teaser.dart",
        "ios-cn/lib/presentation/pages/subscription/subscription_page.dart",
        "ios-global/lib/presentation/pages/subscription/subscription_page.dart",
        "android-global/lib/core/theme/app_localizations.dart",
        "android-global/lib/presentation/pages/home/widgets/premium_teaser.dart",
    ]
    for rel in paths:
        text = (ROOT / rel).read_text(encoding="utf-8")
        for needle in needles:
            assert needle not in text, rel
