"""B2-R1013-5: push logs must not include a device token."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_notification_logs_do_not_slice_device_tokens():
    text = (ROOT / "backend/app/router/notifications.py").read_text(encoding="utf-8")
    assert "device_token[:20]" not in text
    assert "request.token[:20]" not in text
    assert "推送已提交" in text
    assert "已注册设备" in text
