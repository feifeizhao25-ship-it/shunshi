"""REQ-S29: the international welcome button continues to login."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_welcome_get_started_opens_login():
    for app in ("android-global", "ios-global"):
        text = (
            ROOT / app / "lib/presentation/pages/welcome/welcome_to_seasons_page.dart"
        ).read_text(encoding="utf-8")
        assert "onPressed: () => context.go('/login')" in text
