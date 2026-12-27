"""Skills 页的「日常练习」：英文请求得到英文，字段就是客户端解析的那几个。"""
import re

import pytest
from fastapi.testclient import TestClient
from tests.signed_in_client import SignedInClient

from app.main import app
from app.skills.skill_registry import skill_registry

client = TestClient(app)
signed_in = SignedInClient(app)
CJK = re.compile(r"[\u4e00-\u9fff]")
GLOBAL = {"X-App-Market": "global", "Accept-Language": "en-US"}


def test_practices_without_sources_stay_offline():
    body = client.get("/api/v1/skills/practices", headers=GLOBAL).json()
    assert body["locale"] == "en"
    assert body["skills"] == []
    assert body["count"] == 0
    assert skill_registry.released("cn") == []


def test_a_sourced_practice_is_listed_and_keeps_its_language():
    skill = skill_registry.get("generate_daily_plan_sleep")
    old_sources, old_method = list(skill.sources), skill.method
    skill.sources = ["公开页"]
    skill.method = "摘录"
    try:
        body = client.get("/api/v1/skills/practices", headers=GLOBAL).json()
        assert body["count"] == len(body["skills"]) == 1
        item = body["skills"][0]
        assert item["id"] == "sleep_optimization"
        assert set(item) >= {"id", "skill_id", "name", "description", "category", "is_premium"}
        assert not CJK.search(item["name"] + item["description"])
        home = client.get("/api/v1/skills/practices", headers={"X-App-Market": "cn"}).json()
        assert home["locale"] == "zh"
        assert CJK.search(home["skills"][0]["name"])
    finally:
        skill.sources = old_sources
        skill.method = old_method


def test_the_internal_catalogue_keeps_its_shape_for_the_domestic_apps_and_admin():
    data = client.get("/api/v1/skills?limit=3").json()
    assert isinstance(data, list) and {"skill_id", "name", "description"} <= set(data[0])


def test_practices_is_not_swallowed_by_the_skill_id_route():
    assert client.get("/api/v1/skills/practices", headers=GLOBAL).status_code == 200


class _FakeResult:
    class status:
        value = "success"
    final_response = "这份内容未通过安全检查"
    skills_executed: list = []
    total_tokens = 0
    total_latency_ms = 0
    safety_flag = "medical"
    follow_up = None


class _FakeOrchestrator:
    seen = None

    async def execute(self, user_message, **kwargs):
        _FakeOrchestrator.seen = user_message
        return _FakeResult()


pytestmark = pytest.mark.signed_in


@pytest.fixture()
def fake_execute(monkeypatch):
    from app.router import skills as skills_router
    from app.skill_access import SkillAccess, get_skill_access

    monkeypatch.setattr(skills_router, "get_orchestrator", lambda: _FakeOrchestrator())
    app.dependency_overrides[get_skill_access] = lambda: SkillAccess("user-001", True)
    yield
    app.dependency_overrides.pop(get_skill_access, None)


def test_english_execute_asks_for_english_and_never_returns_chinese(fake_execute):
    r = signed_in.post(
        "/api/v1/skills/execute",
        headers=GLOBAL,
        json={"user_id": "user-001", "message": "Help me wind down", "skill_ids": ["generate_emotion_mindful_pause"]},
    )
    assert r.status_code == 200, r.text
    assert "Please answer in English" in _FakeOrchestrator.seen
    assert not CJK.search(r.json()["final_response"])
    assert "safety check" in r.json()["final_response"]


def test_chinese_execute_is_untouched(fake_execute):
    r = signed_in.post(
        "/api/v1/skills/execute",
        headers={"X-App-Market": "cn"},
        json={"user_id": "user-001", "message": "请给我建议", "skill_ids": ["generate_emotion_mindful_pause"]},
    )
    assert r.json()["final_response"] == "这份内容未通过安全检查"
    assert "English" not in _FakeOrchestrator.seen
