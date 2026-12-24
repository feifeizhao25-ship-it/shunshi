"""体质动态档案时间线：只展示真实历史，空态不编造。"""
import pytest

pytestmark = pytest.mark.signed_in


def _answers():
    return [{"question_id": i, "option_index": 1} for i in range(1, 26)]


def test_timeline_empty_without_history(client):
    data = client.get("/api/v1/constitution/timeline").json()["data"]
    assert data["empty"] is True
    assert data["items"] == []
    assert data["can_compare"] is False
    assert data["comparison"] is None
    assert "不会展示示例" in data["empty_message"]
    assert data["disclaimer"] == "仅供参考，不构成医疗诊断"
    history = client.get("/api/v1/constitution/history").json()["data"]
    assert history["empty"] is True
    assert history["items"] == []


def test_two_records_show_timeline_and_comparison(client):
    user_id = client.default_user_id
    first = client.post("/api/v1/constitution/submit", json={"user_id": user_id, "answers": _answers()})
    assert first.status_code == 200, first.text
    assert first.json()["disclaimer"] == "仅供参考，不构成医疗诊断"
    second_answers = [{"question_id": i, "option_index": 0} for i in range(1, 26)]
    second = client.post("/api/v1/constitution/submit", json={"user_id": user_id, "answers": second_answers})
    assert second.status_code == 200, second.text

    timeline = client.get("/api/v1/constitution/timeline").json()["data"]
    assert timeline["empty"] is False
    assert timeline["count"] >= 2
    assert timeline["can_compare"] is True
    assert timeline["comparison"]["summary"]
    for item in timeline["items"]:
        assert item["source"]
        assert item["disclaimer"] == "仅供参考，不构成医疗诊断"
        assert item["primary_name"]
        assert item["created_at"]


def test_timeline_requires_login():
    from fastapi.testclient import TestClient
    from app.main import app

    anonymous = TestClient(app)
    assert anonymous.get("/api/v1/constitution/timeline").status_code == 401
    assert anonymous.get("/api/v1/constitution/history").status_code == 401


def test_analyzer_timeline_does_not_invent_records():
    from app.rag.constitution_analyzer import build_timeline

    empty = build_timeline([])
    assert empty["empty"] is True
    assert empty["items"] == []
    filled = build_timeline([
        {"id": "a", "primary_type": "qixu", "scores": {"qixu": 3}, "created_at": "2026-01-01"},
        {"id": "b", "primary_type": "pinghe", "scores": {"pinghe": 4}, "created_at": "2026-06-01"},
    ])
    assert filled["can_compare"] is True
    assert "气虚质" in filled["comparison"]["summary"] or "平和质" in filled["comparison"]["summary"]
