"""诊断报告 P2-05a：节气页倒计时（/solar-terms/enhanced/current）要跟测试时钟走。

/solar-terms/current 早就认 X-Shunshi-Test-Now，节气页用的 enhanced 接口却一直按真实日期算倒计时。
"""
from datetime import date

from app.utils.solar_term_calendar import next_term, term_on

PIN = "2026-11-04T21:00:00+08:00"


def test_enhanced_current_follows_the_test_clock(client):
    pinned = client.get("/api/v1/solar-terms/enhanced/current", headers={"X-Shunshi-Test-Now": PIN})
    assert pinned.status_code == 200, pinned.text
    data = pinned.json()["data"]
    day = date(2026, 11, 4)
    next_name, next_day = next_term(day)
    assert data["current"]["name"] == term_on(day)
    assert data["next"]["name"] == next_name
    assert data["next"]["countdown_days"] == (next_day - day).days


def test_enhanced_current_matches_current_under_the_same_clock(client):
    headers = {"X-Shunshi-Test-Now": PIN}
    plain = client.get("/api/v1/solar-terms/current", headers=headers).json()["data"]
    enhanced = client.get("/api/v1/solar-terms/enhanced/current", headers=headers).json()["data"]
    assert enhanced["current"]["name"] == plain["name"]
