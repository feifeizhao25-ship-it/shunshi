"""Ordinary users must never receive 待审核 content from library/search/recommend."""
from __future__ import annotations

import pytest

from app.database.db import get_db, init_db


PENDING_ID = "pending-review-leak-001"
PENDING_TITLE = "待审核枸杞试饮"


def _insert_pending():
    init_db()
    db = get_db()
    db.execute(
        """
        INSERT OR REPLACE INTO contents
        (id, title, description, type, category, tags, locale, review_status)
        VALUES (?, ?, ?, 'tea', '茶饮', '["枸杞"]', 'zh-CN', '待审核')
        """,
        (PENDING_ID, PENDING_TITLE, "这条内容还没有人工审核通过"),
    )
    db.commit()


@pytest.mark.signed_in
def test_ordinary_user_recommend_hides_pending_review(client):
    _insert_pending()
    response = client.get("/api/v1/contents/recommend", params={"limit": 20})
    assert response.status_code == 200, response.text
    items = response.json()["data"]["items"]
    assert all(item.get("review_status") in ("已审核", "reviewed") for item in items)
    assert all(item.get("id") != PENDING_ID for item in items)


def test_ordinary_user_knowledge_search_hides_pending_review(client):
    _insert_pending()
    response = client.get("/api/v1/knowledge/search", params={"q": "枸杞", "top_k": 40})
    assert response.status_code == 200
    results = response.json()["data"]["results"]
    assert all(item.get("review_status") in ("已审核", "reviewed") for item in results)
    assert all(item.get("id") != PENDING_ID for item in results)
    assert PENDING_TITLE not in str(results)


def test_ordinary_user_content_search_and_detail_hide_pending_review(client):
    _insert_pending()
    search = client.get("/api/v1/contents/search", params={"q": "待审核枸杞", "limit": 20})
    assert search.status_code == 200
    items = search.json()["data"]["items"]
    assert all(item.get("id") != PENDING_ID for item in items)
    detail = client.get(f"/api/v1/contents/{PENDING_ID}")
    assert detail.status_code == 404


def test_admin_review_queue_can_see_pending_review(client):
    _insert_pending()
    denied = client.get("/api/v1/contents/review-queue")
    assert denied.status_code == 403


@pytest.mark.admin_signed_in
def test_admin_review_queue_lists_pending_for_admin(client):
    _insert_pending()
    response = client.get("/api/v1/contents/review-queue")
    assert response.status_code == 200, response.text
    ids = [item["id"] for item in response.json()["data"]["items"]]
    assert PENDING_ID in ids
