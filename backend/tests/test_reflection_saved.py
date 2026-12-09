"""REQ-D3-19-S: the reflection page stores the note before it says it was recorded."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_reflection_is_saved_before_the_recorded_screen():
    for app in ("android-cn", "ios-cn"):
        text = (ROOT / app / "lib/presentation/pages/reflection/reflection_page.dart").read_text(encoding="utf-8")
        assert "调用provider保存数据" not in text
        assert "reflection_latest" in text
        assert "已记录" in text
        assert text.index("reflection_latest") < text.index("已记录")
