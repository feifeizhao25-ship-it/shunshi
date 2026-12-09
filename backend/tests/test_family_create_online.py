"""REQ-R5X-7: creating a family must not invent a local invite code when the server is down."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PAGE = ROOT / "ios-cn/lib/presentation/pages/family/family_page.dart"


def test_ios_family_create_does_not_invent_an_offline_code():
    text = PAGE.read_text(encoding="utf-8")
    assert "离线模式" not in text
    assert "'family_id': 'local'" not in text
    assert "暂时没能创建家庭" in text
