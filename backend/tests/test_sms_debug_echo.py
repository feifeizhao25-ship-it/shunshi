"""REQ-S30: the legacy SMS route must not return a code unless SMS_DEBUG_ECHO=1."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_legacy_sms_send_is_closed_unless_echo_is_explicit():
    text = (ROOT / "backend/app/router/auth.py").read_text(encoding="utf-8")
    start = text.index("async def send_sms_code")
    end = text.index("async def verify_sms_code")
    body = text[start:end]
    assert 'os.getenv("SMS_DEBUG_ECHO") != "1"' in body
    assert "短信服务暂未开通" in body
    assert "APP_ENV" not in body
    assert "_debug_code" in body
