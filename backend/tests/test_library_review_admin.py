"""官方资料库：待审核默认隐藏，管理端预览与审核放行。"""
from __future__ import annotations

from datetime import date

from app.library import store
from tests.signed_in_client import SignedInClient
from app.main import app


SOLAR_TERMS = (
    "立春", "雨水", "惊蛰", "春分", "清明", "谷雨",
    "立夏", "小满", "芒种", "夏至", "小暑", "大暑",
    "立秋", "处暑", "白露", "秋分", "寒露", "霜降",
    "立冬", "小雪", "大雪", "冬至", "小寒", "大寒",
)


def test_new_official_entries_stay_pending_and_hidden_by_default(tmp_path, monkeypatch):
    monkeypatch.setenv("SHUNSHI_LIBRARY_DIR", str(tmp_path / "lib"))
    monkeypatch.delenv("SHUNSHI_LIBRARY_SHOW_PENDING", raising=False)
    doc = store.load_document()
    assert len(doc["entries"]) >= 80
    assert all(e.get("review_status") == "待审核" for e in doc["entries"])
    visible = store.annotated(date.today(), "zh", preview=False)
    assert visible == []
    preview = store.annotated(date.today(), "zh", preview=True)
    assert len(preview) == len(doc["entries"])
    cats = {e["category"] for e in doc["entries"]}
    for needed in ("节气", "体质", "药食同源", "穴位保健", "睡眠与情绪", "日常食养"):
        assert needed in cats
    titles = " ".join(e["title"] for e in doc["entries"])
    for term in SOLAR_TERMS:
        assert term in titles, term


def test_admin_library_requires_admin_login(anonymous_client):
    assert anonymous_client.get("/api/v1/admin/library/entries").status_code == 401
    assert anonymous_client.post("/api/v1/admin/library/preview", json={"enabled": True}).status_code == 401
    assert anonymous_client.post("/api/v1/admin/library/approve/ss-lib-001", json={"reviewer": "值班审核员"}).status_code == 401


def test_admin_preview_and_approve_flow(tmp_path, monkeypatch, admin_client):
    monkeypatch.setenv("SHUNSHI_LIBRARY_DIR", str(tmp_path / "lib"))
    monkeypatch.delenv("SHUNSHI_LIBRARY_SHOW_PENDING", raising=False)
    listed = admin_client.get("/api/v1/admin/library/entries")
    assert listed.status_code == 200
    body = listed.json()
    assert body["pending_count"] >= 40
    assert body["preview_pending"] is False

    guest = SignedInClient(app)
    hidden = guest.get("/api/v1/library/entries")
    assert hidden.status_code == 200
    assert hidden.json()["entries"] == []

    preview = admin_client.post("/api/v1/admin/library/preview", json={"enabled": True})
    assert preview.status_code == 200
    assert preview.json()["preview_pending"] is True
    shown = guest.get("/api/v1/library/entries")
    assert len(shown.json()["entries"]) >= 40

    first = body["entries"][0]["id"]
    denied = admin_client.post(f"/api/v1/admin/library/approve/{first}", json={"reviewer": "  "})
    assert denied.status_code == 422

    ok = admin_client.post(f"/api/v1/admin/library/approve/{first}", json={"reviewer": "值班审核员"})
    assert ok.status_code == 200
    assert ok.json()["review_status"] == "已审核"

    admin_client.post("/api/v1/admin/library/preview", json={"enabled": False})
    after = guest.get("/api/v1/library/entries").json()["entries"]
    assert any(e["id"] == first and e["review_status"] == "已审核" for e in after)
    assert all(e["review_status"] == "已审核" for e in after)
