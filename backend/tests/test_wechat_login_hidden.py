"""REQ-D3-16: WeChat login is not wired, so the domestic login pages do not offer it."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_domestic_login_does_not_offer_unwired_wechat():
    for app in ("android-cn", "ios-cn"):
        text = (ROOT / app / "lib/presentation/pages/login/login_page.dart").read_text(encoding="utf-8")
        assert "_wechatLogin" not in text
        assert "微信登录即将开放" not in text
        assert "label: '微信'" not in text
