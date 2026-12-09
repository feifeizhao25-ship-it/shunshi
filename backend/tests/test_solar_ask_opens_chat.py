"""REQ-D3-P: the solar consult card opens chat instead of a toast."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_solar_consult_card_opens_chat():
    for app in ("android-cn", "ios-cn"):
        text = (ROOT / app / "lib/presentation/pages/solar/solar_term_detail_page.dart").read_text(encoding="utf-8")
        assert "onTap: () => context.push('/chat')" in text
        assert "向AI顺时助手了解更多" not in text
