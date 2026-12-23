"""节气连续陪伴：七日小计划、一键打卡、节气回看卡。"""
import pytest

pytestmark = pytest.mark.signed_in

CLOCK = {"X-Shunshi-Test-Now": "2026-12-23T08:00:00+08:00"}


def test_plan_covers_rest_diet_movement_mood(client):
    data = client.get("/api/v1/solar-companion/plan", headers=CLOCK).json()["data"]
    assert data["term"]
    assert data["positioning"] == "跟着节气过日子的自我管理陪伴"
    assert "不构成医疗诊断" in data["disclaimer"]
    assert data["ai_generated"] is False
    assert len(data["days"]) == 7
    day = data["days"][0]
    for key in ("rest", "diet", "movement", "mood"):
        assert day[key]
    blob = str(data)
    for banned in ("排毒", "祛湿", "调理", "治疗", "体质诊断"):
        assert banned not in blob


def test_one_tap_checkin_and_review_card(client):
    plan = client.get("/api/v1/solar-companion/plan", headers=CLOCK).json()["data"]
    empty = client.get("/api/v1/solar-companion/review", headers=CLOCK).json()["data"]
    assert empty["empty"] is True
    assert empty["checkin_count"] == 0
    assert "不会补写示例" in empty["summary"]

    checked = client.post("/api/v1/solar-companion/checkin", json={}, headers=CLOCK)
    assert checked.status_code == 200, checked.text
    review = client.get("/api/v1/solar-companion/review", headers=CLOCK).json()["data"]
    assert review["title"] == "这一节气我做到了什么"
    assert review["empty"] is False
    assert review["checkin_count"] == 1
    assert review["speak_text"]
    assert review["share_text"]
    assert review["voice_entry"] == "播报这张回看卡"
    assert review["family_share_entry"] == "分享给家人"
    share = client.get("/api/v1/solar-companion/share-card", headers=CLOCK).json()["data"]
    assert share["text"]
    assert plan["term"] in share["text"] or plan["term"] in review["term"]


def test_checkin_requires_login():
    from fastapi.testclient import TestClient
    from app.main import app

    anonymous = TestClient(app)
    response = anonymous.post("/api/v1/solar-companion/checkin", json={})
    assert response.status_code == 401
    assert "请先登录" in response.text


def test_followup_scheduler_accepts_solar_term_plan():
    from app.database.db import get_db
    from app.services.followup_scheduler import FollowUpScheduler, FollowUpType, VALID_TYPES

    assert FollowUpType.SOLAR_TERM_PLAN in VALID_TYPES
    db = get_db()
    db.execute(
        """INSERT OR IGNORE INTO users (id, name, password_hash, created_at, updated_at)
           VALUES (?, '用户', '', datetime('now'), datetime('now'))""",
        ("user-solar-plan",),
    )
    db.commit()
    result = FollowUpScheduler().create_solar_term_plan_reminder("user-solar-plan", term_name="冬至")
    assert result.get("followup_type") == FollowUpType.SOLAR_TERM_PLAN or result.get("type") == FollowUpType.SOLAR_TERM_PLAN or "id" in result
