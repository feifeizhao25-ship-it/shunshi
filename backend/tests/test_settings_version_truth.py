"""REQ-D4S-15: international settings do not show an invented cache size or version."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _pubspec_version(app: str) -> str:
    for line in (ROOT / app / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
        if line.startswith("version:"):
            return line.split(":", 1)[1].strip().split("+", 1)[0]
    raise AssertionError(app)


def test_settings_version_matches_pubspec_and_cache_is_real():
    for app in ("android-global", "ios-global"):
        version = _pubspec_version(app)
        settings = (ROOT / app / "lib/presentation/pages/settings/settings_page_v2.dart").read_text(encoding="utf-8")
        assert "124.5 MB" not in settings
        assert "Version 2.4.0" not in settings
        assert f"Version {version}" in settings
        assert "imageCache.clear()" in settings
        assert "Image cache cleared" in settings
    about_android = (ROOT / "android-global/lib/core/theme/app_localizations.dart").read_text(encoding="utf-8")
    about_ios = (ROOT / "ios-global/lib/presentation/pages/about/about_page.dart").read_text(encoding="utf-8")
    assert "Version 2.4.0" not in about_android
    assert "Version 1.0.0" in about_android
    assert "Version 2.4.0" not in about_ios
    assert "Version 1.0.0" in about_ios
