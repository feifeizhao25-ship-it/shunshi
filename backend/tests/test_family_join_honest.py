"""REQ-D3-19: a local family model must not mark the user as joined without the server."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FILES = (
    "android-cn/lib/data/models/family.dart",
    "ios-cn/lib/data/models/family.dart",
    "android-global/lib/data/models/family.dart",
)


def test_family_models_do_not_pretend_a_join():
    for rel in FILES:
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert "familyId: 'joined'" not in text
        assert "已加入的家庭" not in text
        assert "Joined Family" not in text
