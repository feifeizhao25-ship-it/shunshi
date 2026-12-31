"""升级线 B：小组件真实快照、海报脱敏、提醒相关数据口径。"""
from datetime import date

import pytest

from app.services.share_poster import build_family_care_poster, build_review_poster
from app.services.widget_snapshot import EMPTY_STREAK, EMPTY_TODAY, consecutive_streak

CLOCK = {"X-Shunshi-Test-Now": "2026-12-23T08:00:00+08:00"}


def test_consecutive_streak_counts_real_days_only():
    today = date(2026, 12, 23)
    assert consecutive_streak([], today) == 0
    assert consecutive_streak(["2026-12-23", "2026-12-22", "2026-12-21"], today) == 3
    assert consecutive_streak(["2026-12-22", "2026-12-21"], today) == 2
    assert consecutive_streak(["2026-12-20"], today) == 0


def test_today_widget_unsigned_uses_real_empty_copy(anonymous_client):
    data = anonymous_client.get("/api/v1/widget/data/today", headers=CLOCK).json()["data"]
    assert data["solar_term"]
    assert data["today_one_thing"] == EMPTY_TODAY
    assert data["streak_days"] == 0
    assert data["signed_in"] is False
    assert "示例" in data["empty_hint"]
    blob = str(data)
    for banned in ("排毒", "祛湿", "调理", "胆经", "强身健体"):
        assert banned not in blob


@pytest.mark.signed_in
def test_today_widget_reads_real_plan_and_checkin(client):
    empty = client.get("/api/v1/widget/data/today", headers=CLOCK).json()["data"]
    assert empty["signed_in"] is True
    assert empty["solar_term"]
    assert empty["today_one_thing"]
    assert empty["today_one_thing"] != EMPTY_TODAY
    assert empty["streak_days"] == 0
    assert empty["empty"] is True
    assert EMPTY_STREAK in empty["empty_hint"] or EMPTY_STREAK in empty["streak_label"]

    checked = client.post("/api/v1/solar-companion/checkin", json={}, headers=CLOCK)
    assert checked.status_code == 200, checked.text
    filled = client.get("/api/v1/widget/data/today", headers=CLOCK).json()["data"]
    assert filled["today_checked"] is True
    assert filled["streak_days"] >= 1
    assert filled["empty"] is False
    assert "今天已记下" in filled["today_one_thing"]


@pytest.mark.signed_in
def test_share_card_includes_desensitized_poster(client):
    client.post("/api/v1/solar-companion/checkin", json={}, headers=CLOCK)
    share = client.get("/api/v1/solar-companion/share-card", headers=CLOCK).json()["data"]
    poster = share["poster"]
    assert poster["desensitized"] is True
    assert poster["brand"] == "暖时禾"
    assert poster["kind"] == "solar_review"
    assert "不构成医疗诊断" in poster["disclaimer"]
    blob = str(poster)
    for banned in ("睡眠时长", "心情分数", "精力", "taboo", "诊断结果"):
        assert banned not in blob


def test_review_poster_omits_health_metrics():
    poster = build_review_poster({
        "term": "冬至",
        "empty": False,
        "checkin_count": 2,
        "share_title": "冬至回看卡",
        "share_text": "分享",
        "disclaimer": "以上内容仅供日常生活参考，不构成医疗诊断。",
        "sleep_hours": 7.5,
        "mood": "焦虑",
        "ai_generated": False,
    })
    blob = str(poster)
    assert "7.5" not in blob
    assert "焦虑" not in blob
    assert poster["checkin_count"] == 2


def test_family_poster_strips_private_notes():
    poster = build_family_care_poster({
        "term": "冬至",
        "member_name": "张三",
        "relation": "母亲",
        "diet": "饮食：晚饭清淡",
        "rest": "作息：晚上十点前休息",
        "taboo": "禁忌：不吃香菜",
        "disclaimer": "以上内容仅供日常生活参考，不构成医疗诊断。",
        "ai_generated": False,
    })
    blob = str(poster)
    assert "张三" not in blob
    assert "晚饭清淡" not in blob
    assert "不吃香菜" not in blob
    assert "母亲" in poster["subtitle"]
    assert poster["desensitized"] is True


@pytest.mark.signed_in
def test_family_care_api_returns_desensitized_poster(client):
    created = client.post("/api/v1/family/members", json={"name": "家人甲", "relation": "parent", "age": 60})
    assert created.status_code == 200, created.text
    member_id = created.json()["id"]
    client.patch(
        f"/api/v1/family/members/{member_id}/profile",
        json={"diet_notes": "晚饭清淡", "rest_notes": "晚上十点前休息", "taboo_notes": "不吃香菜"},
    )
    care = client.get(f"/api/v1/family/members/{member_id}/seasonal-care", headers=CLOCK).json()["data"]
    poster = care["poster"]
    blob = str(poster)
    assert "家人甲" not in blob
    assert "晚饭清淡" not in blob
    assert "不吃香菜" not in blob
    assert poster["kind"] == "family_care"
    assert poster["subtitle"] == "给父母的日常关怀"
    assert poster["summary"] != poster["subtitle"]
    assert "parent" not in blob


def test_widget_daily_tip_avoids_medical_claims(client):
    tip = client.get("/api/v1/widget/data/daily-tip").json()["data"]["tip"]
    for banned in ("胆经", "强身健体", "调和气血", "伤及脏腑"):
        assert banned not in tip
