"""REQ-D3-13: the meditation settings button opens the settings page."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_meditation_settings_opens_settings():
    for app in ("android-cn", "ios-cn"):
        text = (ROOT / app / "lib/presentation/pages/meditation/meditation_focus_page.dart").read_text(encoding="utf-8")
        assert "tooltip: '设置'" in text
        assert "context.push('/settings')" in text
