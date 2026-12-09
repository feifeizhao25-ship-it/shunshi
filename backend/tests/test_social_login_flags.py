"""B2-S05-06: Google and Apple login stay in code and stay off by default."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_google_and_apple_login_default_off():
    for app in ("android-global", "ios-global"):
        text = (ROOT / app / "lib/presentation/pages/login/login_page.dart").read_text(encoding="utf-8")
        assert "bool.fromEnvironment(\n  'GOOGLE_LOGIN_ENABLED',\n  defaultValue: false,\n)" in text
        assert "bool.fromEnvironment(\n  'APPLE_LOGIN_ENABLED',\n  defaultValue: false,\n)" in text
        assert "if (kGoogleLoginEnabled)" in text
        assert "if (kAppleLoginEnabled)" in text
        assert "Future<void> _googleLogin()" in text
        assert "Future<void> _appleLogin()" in text
        assert "onTap: _guestLogin" in text
