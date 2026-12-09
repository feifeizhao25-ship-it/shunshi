"""试用天数待主人定。TRIAL_DAYS 留空时不展示、不发放。测试里的数字只证明配置能读到。"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

_SOURCES = (
    "backend/app/seasons_plans.py",
    "backend/app/router/seasons_subscription.py",
    "backend/app/router/stripe.py",
    "backend/app/router/subscription.py",
    "backend/app/services/stripe_service.py",
)


def test_sources_do_not_hardcode_a_trial_length():
    for rel in _SOURCES:
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert "trial_period_days" not in text or "configured_trial_days" in text or "stripe_subscription_data" in text
        assert '"trial_days": 7' not in text
        assert '"trial_days": 14' not in text
        assert '"trial_days": 0' not in text
        assert "trial_period_days\": 7" not in text
        assert "trial_period_days\": 0" not in text
    plans = (ROOT / "backend/app/seasons_plans.py").read_text(encoding="utf-8")
    assert "79.99" in plans
    assert "159.99" in plans
    assert 'os.getenv("TRIAL_DAYS"' in plans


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


def test_empty_trial_config_grants_nothing(monkeypatch):
    monkeypatch.delenv("TRIAL_DAYS", raising=False)
    from app.seasons_plans import configured_trial_days, stripe_subscription_data

    assert configured_trial_days() is None
    payload = stripe_subscription_data({"user_id": "u"})
    assert "trial_period_days" not in payload


def test_trial_config_is_read_when_the_owner_sets_it(monkeypatch):
    monkeypatch.setenv("TRIAL_DAYS", "9")
    from app.seasons_plans import configured_trial_days, stripe_subscription_data

    assert configured_trial_days() == 9
    assert stripe_subscription_data({"user_id": "u"})["trial_period_days"] == 9
