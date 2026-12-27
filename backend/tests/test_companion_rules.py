from app.aigc import AI_IDENTITY_NOTICE
from app.services.continuous_use import REMINDER_INTERVAL_SECONDS, REMINDER_TEXT


def test_identity_and_two_hour_reminder_stay_explicit():
    assert "不是真人" in AI_IDENTITY_NOTICE
    assert REMINDER_INTERVAL_SECONDS == 2 * 60 * 60
    assert "2 小时" in REMINDER_TEXT
