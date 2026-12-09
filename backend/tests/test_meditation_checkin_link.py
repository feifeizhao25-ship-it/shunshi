"""REQ-D3-17: the meditation check-in button opens the daily check-in page."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_meditation_checkin_opens_daily_checkin():
    for app in ("android-cn", "ios-cn"):
        text = (ROOT / app / "lib/presentation/pages/meditation/meditation_focus_page.dart").read_text(encoding="utf-8")
        assert "context.push('/daily-checkin')" in text
        assert "label: Text('打卡'" in text
        assert "Text('Check-in'" not in text
