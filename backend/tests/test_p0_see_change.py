"""P0 升级线 A：看见变化闭环、档案个性化、年度回顾。不编造趋势。"""
import json

import pytest

pytestmark = pytest.mark.signed_in

CLOCK = {"X-Shunshi-Test-Now": "2026-12-23T08:00:00+08:00"}


def test_checkin_persists_completed_items_and_old_empty_body(client):
    old = client.post("/api/v1/solar-companion/checkin", json={}, headers=CLOCK)
    assert old.status_code == 200, old.text
    saved = client.post(
        "/api/v1/solar-companion/checkin",
        json={"completed_items": ["rest", "diet"], "feeling": "晚饭后走了一圈"},
        headers=CLOCK,
    )
    assert saved.status_code == 200, saved.text
    data = saved.json()["data"]
    assert data["completed_items"] == ["rest", "diet"]
    assert "作息" in data["message"]
    plan = client.get("/api/v1/solar-companion/plan", headers=CLOCK).json()["data"]
    assert plan["today_checked"] is True
    assert plan["today_completed_items"] == ["rest", "diet"]
    review = client.get("/api/v1/solar-companion/review", headers=CLOCK).json()["data"]
    assert review["checkin_count"] == 1
    assert any("作息" in line and "饮食" in line for line in review["highlights"])
    assert review["completed_items"][0]["feeling"] == "晚饭后走了一圈"


def test_checkin_rejects_unknown_action(client):
    response = client.post(
        "/api/v1/solar-companion/checkin",
        json={"completed_items": ["排毒"]},
        headers=CLOCK,
    )
    assert response.status_code == 400
    assert "作息" in response.text


def test_review_status_empty_does_not_invent_curve(client):
    client.post("/api/v1/solar-companion/checkin", json={"completed_items": ["mood"]}, headers=CLOCK)
    review = client.get("/api/v1/solar-companion/review", headers=CLOCK).json()["data"]
    assert review["status_empty"] is True
    assert review["can_compare_status"] is False
    assert review["status"]["comparison"] is None
    assert "不会补写示例" in review["status_empty_message"]
    blob = json.dumps(review, ensure_ascii=False)
    assert "示例曲线" in blob or "不会补写示例" in blob


def test_review_compares_real_journal_scores(client):
    uid = client.default_user_id
    first = client.post(
        "/api/v1/journal/entry",
        json={"user_id": uid, "date": "2026-12-22", "mood": 2, "energy": 2, "sleep_quality": 2},
        headers=CLOCK,
    )
    assert first.status_code == 200, first.text
    second = client.post(
        "/api/v1/journal/entry",
        json={"user_id": uid, "date": "2026-12-23", "mood": 4, "energy": 5, "sleep_quality": 4},
        headers=CLOCK,
    )
    assert second.status_code == 200, second.text
    client.post("/api/v1/solar-companion/checkin", json={"completed_items": ["rest"]}, headers=CLOCK)
    review = client.get("/api/v1/solar-companion/review", headers=CLOCK).json()["data"]
    assert review["status_empty"] is False
    assert review["can_compare_status"] is True
    items = {item["key"]: item for item in review["status"]["comparison"]["items"]}
    assert items["mood"]["early_average"] == 2
    assert items["mood"]["later_average"] == 4
    assert items["energy"]["later_average"] == 5
    assert items["sleep_quality"]["early_average"] == 2
    assert "疗效" in items["mood"]["summary"]
    assert "不是疗效评估" in items["mood"]["summary"]


def test_single_status_day_does_not_claim_change(client):
    uid = client.default_user_id
    posted = client.post(
        "/api/v1/journal/entry",
        json={"user_id": uid, "date": "2026-12-23", "mood": 3, "energy": 3, "sleep_quality": 3},
        headers=CLOCK,
    )
    assert posted.status_code == 200, posted.text
    review = client.get("/api/v1/solar-companion/review", headers=CLOCK).json()["data"]
    assert review["status_empty"] is False
    assert review["can_compare_status"] is False
    assert review["status"]["comparison"] is None
    assert review["status"]["need_more_message"]


def test_plan_uses_archive_and_keeps_audience_filter(client):
    uid = client.default_user_id
    region = client.put("/api/v1/settings/region", json={"province": "广东"})
    assert region.status_code == 200, region.text
    from app.simple_models import UserSetting
    import json as _json

    session = client.app.state.session_factory()
    try:
        session.merge(UserSetting(user_id=uid, key="profile:habits", value=_json.dumps({
            "diet_notes": "晚饭吃得清淡",
            "rest_notes": "尽量早一点休息",
            "taboo_notes": "羊肉",
            "sleep_time": "22:00",
        }, ensure_ascii=False)))
        session.merge(UserSetting(user_id=uid, key="profile:constitution", value=_json.dumps({"label": "阴虚"})))
        session.merge(UserSetting(user_id=uid, key="profile:onboarding", value=_json.dumps({
            "life_stage": "孕期",
            "support_time": "晚上",
        }, ensure_ascii=False)))
        session.commit()
    finally:
        session.close()

    plan = client.get("/api/v1/solar-companion/plan", headers=CLOCK).json()["data"]
    blob = json.dumps(plan, ensure_ascii=False)
    assert plan["recommend_reasons"]
    assert any("广东" in reason or "华南" in reason for reason in plan["recommend_reasons"])
    assert any("饮食禁忌" in reason or "羊肉" in reason for reason in plan["recommend_reasons"])
    foods_in_plan = "".join(day["diet"].split("避开")[0] for day in plan["days"])
    assert "羊肉" not in foods_in_plan
    assert any("羊肉" in day["diet"] for day in plan["days"])
    assert any("孕期" in note for note in plan["audience_notes"])
    assert "不构成医疗诊断" in plan["disclaimer"]
    for banned in ("排毒", "祛湿", "治疗", "体质诊断"):
        assert banned not in blob
    assert plan["days"][0]["recommend_reason"]
    assert plan["days"][0]["actions"]


def test_constitution_timeline_overlays_real_status_or_empty(client):
    empty = client.get("/api/v1/constitution/timeline").json()["data"]
    assert empty["status_overlay"] is True
    answers = [{"question_id": i, "option_index": 1} for i in range(1, 26)]
    submitted = client.post("/api/v1/constitution/submit", json={"user_id": client.default_user_id, "answers": answers})
    assert submitted.status_code == 200, submitted.text
    timeline = client.get("/api/v1/constitution/timeline").json()["data"]
    assert timeline["items"]
    assert timeline["items"][0]["status"]["empty"] is True
    assert "不展示示例" in timeline["items"][0]["status"]["empty_message"]

    uid = client.default_user_id
    journal = client.post(
        "/api/v1/journal/entry",
        json={"user_id": uid, "mood": 4, "energy": 3, "sleep_quality": 4},
        headers=CLOCK,
    )
    assert journal.status_code == 200, journal.text
    filled = client.get("/api/v1/constitution/timeline").json()["data"]
    status = filled["items"][-1]["status"]
    # 自测时间是真实今天；日志日期跟测试时钟可能不一致。有记录时必须来自真实日记，没有则保持空态。
    if status["empty"]:
        assert filled["status_overlay_empty"] is True
    else:
        assert status["metrics"]["mood"]["average"] == 4
        assert filled["status_overlay_empty"] is False


def test_annual_review_empty_and_filled(client):
    empty = client.get("/api/v1/solar-companion/annual-review", headers=CLOCK).json()["data"]
    assert empty["empty"] is True
    assert empty["terms"] == []
    assert "不会补写示例" in empty["empty_message"]
    client.post(
        "/api/v1/solar-companion/checkin",
        json={"completed_items": ["movement"], "feeling": "散步十分钟"},
        headers=CLOCK,
    )
    filled = client.get("/api/v1/solar-companion/annual-review?year=2026", headers=CLOCK).json()["data"]
    assert filled["empty"] is False
    assert filled["checkin_count"] == 1
    assert filled["terms"]
    assert filled["terms"][0]["term"]
    assert "动作" in filled["terms"][0]["completed_labels"]
    assert filled["speak_text"]
    assert "不构成医疗诊断" in filled["disclaimer"]


def test_annual_review_requires_login():
    from fastapi.testclient import TestClient
    from app.main import app

    anonymous = TestClient(app)
    assert anonymous.get("/api/v1/solar-companion/annual-review").status_code == 401
    missing = anonymous.get("/api/v1/solar-companion/rhythm-archive")
    assert missing.status_code == 401
    assert missing.json()["detail"] == "请先登录"


def test_previous_term_window_for_dongzhi():
    from datetime import date

    from app.utils.solar_term_calendar import previous_term_window

    window = previous_term_window(date(2026, 12, 23))
    assert window["name"] == "大雪"
    assert window["start"] == "2026-12-07"
    assert window["end"] == "2026-12-21"


def test_review_compares_real_previous_term_scores(client):
    uid = client.default_user_id
    previous = client.post(
        "/api/v1/journal/entry",
        json={"user_id": uid, "date": "2026-12-10", "mood": 2, "energy": 2, "sleep_quality": 2},
        headers=CLOCK,
    )
    assert previous.status_code == 200, previous.text
    current = client.post(
        "/api/v1/journal/entry",
        json={"user_id": uid, "date": "2026-12-23", "mood": 4, "energy": 5, "sleep_quality": 4},
        headers=CLOCK,
    )
    assert current.status_code == 200, current.text
    review = client.get("/api/v1/solar-companion/review", headers=CLOCK).json()["data"]
    previous_term = review["previous_term"]
    assert previous_term["previous_term"] == "大雪"
    assert previous_term["can_compare"] is True
    items = {item["key"]: item for item in previous_term["items"]}
    assert items["mood"]["previous_average"] == 2
    assert items["mood"]["current_average"] == 4
    assert "不是疗效评估" in items["mood"]["summary"]
    assert review["can_compare_previous_term"] is True
    assert "。；" not in previous_term["summary"]
    assert "；睡眠" not in previous_term["summary"]
    assert "与上一节气对照" in review["summary"]
    assert previous_term["summary"] in review["summary"]
    assert "不做对照" not in review["summary"]
    archive = client.get("/api/v1/solar-companion/rhythm-archive", headers=CLOCK).json()["data"]
    assert archive["empty"] is False
    assert archive["previous_term"]["can_compare"] is True
    assert "与上一节气对照" in archive["summary"]
    assert "不做对照" not in archive["summary"]
    assert archive["previous_term"]["summary"] in archive["summary"]
    blob = json.dumps(archive, ensure_ascii=False)
    assert "示例曲线" not in blob or "不会" in blob
    for banned in ("排毒", "治疗", "疗效改善"):
        assert banned not in blob


def test_review_previous_term_empty_does_not_invent_scores(client):
    uid = client.default_user_id
    posted = client.post(
        "/api/v1/journal/entry",
        json={"user_id": uid, "date": "2026-12-23", "mood": 3, "energy": 3, "sleep_quality": 3},
        headers=CLOCK,
    )
    assert posted.status_code == 200, posted.text
    review = client.get("/api/v1/solar-companion/review", headers=CLOCK).json()["data"]
    assert review["previous_term_empty"] is True
    assert review["can_compare_previous_term"] is False
    assert "不会补写" in review["previous_term_empty_message"]
    archive = client.get("/api/v1/solar-companion/rhythm-archive", headers=CLOCK).json()["data"]
    assert archive["empty"] is False
    assert archive["milestones"]
    assert archive["milestones"][0]["id"] == "first_record"


def test_solar_checkin_streak_matches_profile_progress(client):
    saved = client.post("/api/v1/solar-companion/checkin", json={"completed_items": ["rest"]})
    assert saved.status_code == 200, saved.text
    archive = client.get("/api/v1/solar-companion/rhythm-archive").json()["data"]
    widget = client.get("/api/v1/widget/data/today").json()["data"]
    me = client.get("/api/v1/gamification/me").json()
    progress = me.get("data") or me
    assert archive["streak_days"] >= 1
    assert widget["streak_days"] == archive["streak_days"]
    assert progress["streak_days"] == archive["streak_days"]


def test_rhythm_archive_empty_guides_first_record(client):
    archive = client.get("/api/v1/solar-companion/rhythm-archive", headers=CLOCK).json()["data"]
    assert archive["empty"] is True
    assert "不会补写示例" in archive["empty_message"]
    assert archive["guide_first_record"]
    assert archive["milestones"] == []
