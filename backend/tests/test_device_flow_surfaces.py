"""B2-M6-2: the four screens exist, and CI runs flutter analyze.

A device recording of register, birth year, the AI label, and the payment page
was not made here.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _text(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def test_analyze_and_the_four_surfaces_are_present():
    ci = _text(".github/workflows/ci.yml")
    assert "flutter analyze" in ci
    for app in ("android-cn", "ios-cn"):
        assert (ROOT / app / "lib/presentation/pages/login/register_page.dart").is_file()
        setup = _text(f"{app}/lib/presentation/pages/profile/profile_setup_page.dart")
        assert "_buildBirthYearStep" in setup
        assert "你出生在哪一年？" in setup
        lib = ROOT / app / "lib"
        assert any("AI 生成" in p.read_text(encoding="utf-8") for p in lib.rglob("*.dart"))
    assert (ROOT / "android-cn/lib/presentation/pages/subscription/subscription_page_v2.dart").is_file()
    assert (ROOT / "ios-cn/lib/presentation/pages/subscription/subscription_page.dart").is_file()
