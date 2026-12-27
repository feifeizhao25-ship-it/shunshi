"""REQ-D3-16: WeChat login stays in the app, behind a switch that defaults off."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_wechat_login_switch_defaults_off_and_keeps_the_entry():
    for app in ("android-cn", "ios-cn"):
        text = (ROOT / app / "lib/presentation/pages/login/login_page.dart").read_text(encoding="utf-8")
        assert "bool.fromEnvironment(\n  'WECHAT_LOGIN_ENABLED',\n  defaultValue: false,\n)" in text
        assert "_wechatLogin" in text
        assert "微信登录即将开放" in text
        assert "if (kWechatLoginEnabled)" in text
        assert "label: '微信'" in text
