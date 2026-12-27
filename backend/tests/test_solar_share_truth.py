"""B2-D4-SS-7-1: solar share opens the system sheet and does not claim a link was copied."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_solar_share_does_not_claim_a_copied_link():
    pages = [
        "android-cn/lib/presentation/pages/solar/solar_term_detail_page.dart",
        "ios-cn/lib/presentation/pages/solar/solar_term_detail_page.dart",
        "ios-cn/lib/presentation/pages/solar/solar_term_ai_detail_page.dart",
    ]
    for rel in pages:
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert "已复制分享链接" not in text
        assert "SharePlus.instance.share" in text
        assert "—— 来自顺时" in text
    ios_pubspec = (ROOT / "ios-cn/pubspec.yaml").read_text(encoding="utf-8")
    assert "share_plus:" in ios_pubspec
