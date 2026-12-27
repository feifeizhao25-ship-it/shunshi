"""REQ-D3-01: solar detail does not fill missing lists with invented advice."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

_INVENTED = ("太冲穴", "足三里", "合谷穴", "当季蔬果", "温润食物", "踏青", "太极拳")


def test_solar_detail_has_no_invented_fallback_lists():
    for app in ("android-cn", "ios-cn"):
        text = (ROOT / app / "lib/presentation/pages/solar/solar_term_detail_page.dart").read_text(encoding="utf-8")
        for word in _INVENTED:
            assert word not in text, word
        assert "资料还在审核" in text
        assert "return const [];" in text
