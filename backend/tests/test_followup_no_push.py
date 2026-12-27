"""B2-M6-3: follow-up reminders stay on the device. They do not call a push sender."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FILES = (
    "android-cn/lib/data/services/followup_scheduler.dart",
    "ios-cn/lib/data/services/followup_scheduler.dart",
    "android-global/lib/data/services/followup_scheduler.dart",
    "ios-global/lib/data/services/followup_scheduler.dart",
)


def _method(text: str) -> str:
    start = text.index("Future<void> _sendReminder")
    return text[start:text.index("\n  }", start)]


def test_followup_reminder_does_not_send():
    for rel in FILES:
        body = _method((ROOT / rel).read_text(encoding="utf-8"))
        assert "print(" not in body
        assert "dio.post" not in body
        assert "notifications/send" not in body
        assert "不外发" in body or "Do not send" in body
