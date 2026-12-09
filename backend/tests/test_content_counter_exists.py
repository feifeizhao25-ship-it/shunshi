"""REQ-D3-07: liking or viewing a missing content id is not a success."""
import pytest

from app.router import recommend


class _Cursor:
    def __init__(self, rowcount: int):
        self.rowcount = rowcount


class _Db:
    def __init__(self, rowcount: int):
        self.rowcount = rowcount
        self.committed = False

    def execute(self, *_args, **_kwargs):
        return _Cursor(self.rowcount)

    def commit(self):
        self.committed = True


@pytest.mark.asyncio
async def test_like_missing_content_is_not_success(monkeypatch):
    db = _Db(0)
    monkeypatch.setattr("app.database.db.get_db", lambda: db)
    result = await recommend.like_content("missing")
    assert result == {"success": False, "error": "内容不存在"}
    assert db.committed is True


@pytest.mark.asyncio
async def test_view_missing_content_is_not_success(monkeypatch):
    db = _Db(0)
    monkeypatch.setattr("app.database.db.get_db", lambda: db)
    result = await recommend.view_content("missing")
    assert result["success"] is False


@pytest.mark.asyncio
async def test_like_existing_content_succeeds(monkeypatch):
    monkeypatch.setattr("app.database.db.get_db", lambda: _Db(1))
    result = await recommend.like_content("present")
    assert result == {"success": True}
