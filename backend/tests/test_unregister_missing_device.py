"""REQ-D3-09: unregistering a device that is not registered is not a success."""
import pytest

from app.router import notifications


@pytest.mark.asyncio
async def test_unregister_missing_device_is_not_success():
    notifications.device_tokens.clear()
    body = notifications.DeviceTokenRequest(token="missing-token", platform="fcm")
    result = await notifications.unregister_device(body, user_id="nobody")
    assert result["success"] is False
    assert result["message"] == "设备未找到"


@pytest.mark.asyncio
async def test_unregister_known_device_succeeds():
    notifications.device_tokens["device-user"] = [{"token": "known-token", "platform": "fcm"}]
    body = notifications.DeviceTokenRequest(token="known-token", platform="fcm")
    result = await notifications.unregister_device(body, user_id="device-user")
    assert result["success"] is True
    notifications.device_tokens.pop("device-user", None)
