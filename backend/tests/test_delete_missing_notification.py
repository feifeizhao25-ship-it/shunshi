"""REQ-D3-12: deleting a notification that is not there is not a success."""
import pytest
from fastapi import HTTPException

from app.router import notifications as notes


@pytest.mark.asyncio
async def test_delete_missing_notification_is_404():
    notes.notifications.clear()
    with pytest.raises(HTTPException) as exc:
        await notes.delete_notification("missing", user_id="user-a")
    assert exc.value.status_code == 404


@pytest.mark.asyncio
async def test_delete_existing_notification_succeeds():
    notes.notifications["user-a"] = [{"id": "n1", "title": "提醒"}]
    result = await notes.delete_notification("n1", user_id="user-a")
    assert result == {"success": True, "message": "删除成功"}
    assert notes.notifications["user-a"] == []
    notes.notifications.pop("user-a", None)
