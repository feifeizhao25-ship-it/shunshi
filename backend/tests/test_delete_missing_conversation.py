"""REQ-D3-11: deleting a conversation that is not there is not a success."""
import pytest
from fastapi import HTTPException

from app.router import chat


class _Session:
    def get(self, *_args, **_kwargs):
        return None

    def flush(self):
        return None


@pytest.mark.asyncio
async def test_delete_missing_conversation_is_404():
    chat.conversations_db.pop("missing-conv", None)
    with pytest.raises(HTTPException) as exc:
        await chat.delete_conversation("missing-conv", user_id="user-a", session=_Session())
    assert exc.value.status_code == 404


@pytest.mark.asyncio
async def test_delete_own_conversation_succeeds():
    chat.conversations_db["conv-1"] = {"user_id": "user-a", "stored_message_ids": []}
    result = await chat.delete_conversation("conv-1", user_id="user-a", session=_Session())
    assert result == {"success": True, "message": "会话已删除"}
    assert "conv-1" not in chat.conversations_db
