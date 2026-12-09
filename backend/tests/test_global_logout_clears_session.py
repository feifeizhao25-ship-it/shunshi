"""REQ-D3-06: international settings sign-out clears the local session first."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_settings_sign_out_removes_token_before_login():
    for app in ("android-global", "ios-global"):
        text = (ROOT / app / "lib/presentation/pages/settings/settings_page_v2.dart").read_text(encoding="utf-8")
        token = text.index("prefs.remove('auth_token')")
        login = text.index("context.go('/login')")
        assert token < login
        assert "prefs.remove('is_subscribed')" in text
        assert "prefs.remove('user_info')" in text
