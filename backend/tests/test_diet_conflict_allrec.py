"""诊断报告 N6 / P1-09d：保存了清真等饮食习惯的用户，回答里不出现冲突食物（服务端确定性检查）。"""
import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.routers import chat as chat_module
from app.services.diet_conflict import filter_answer

N6_ANSWER = "今晚可以这样吃：\n1. 萝卜排骨汤（清真食材来源注意确认）\n2. 番茄炒蛋配米饭\n3. 清炒时蔬"


def test_halal_drops_pork_line_and_says_so():
    out, n = filter_answer(N6_ANSWER, ["halal"], "zh")
    assert n == 1
    assert "排骨" not in out and "番茄炒蛋" in out and "清炒时蔬" in out
    assert "已去掉 1 条" in out and "清真" in out


def test_caution_lines_are_kept():
    text = "清真饮食不吃猪肉，炖汤可以用牛排骨代替。\n羊排骨炖萝卜也可以。"
    out, n = filter_answer(text, ["halal"], "zh")
    assert n == 0 and out == text


def test_no_saved_diet_changes_nothing():
    assert filter_answer(N6_ANSWER, [], "zh") == (N6_ANSWER, 0)


def test_vegetarian_and_alcohol():
    out, n = filter_answer("1. 清蒸鲈鱼\n2. 香菇青菜\n3. 料酒焖鸡", ["vegetarian", "no_alcohol"], "zh")
    assert n == 2 and "香菇青菜" in out and "鲈鱼" not in out and "料酒" not in out


def test_english_halal():
    out, n = filter_answer("Try these:\n- Honey-glazed ham\n- Lentil soup\n- Avoid pork and wine in sauces", ["halal"], "en")
    assert n == 1 and "Honey-glazed ham" not in out and "Lentil soup" in out
    assert "Avoid pork and wine" in out
    assert "Removed 1 suggestion" in out and "halal" in out
    assert not any("\u4e00" <= ch <= "\u9fff" for ch in out)


def test_everything_removed_still_returns_a_note():
    out, n = filter_answer("萝卜排骨汤", ["halal"], "zh")
    assert n == 1 and "排骨" not in out and out.startswith("（已去掉")


@pytest.fixture()
def halal_client(settings, monkeypatch, chat_redis_url):
    settings.redis_url = chat_redis_url
    settings.model_router_url = "http://fake-gateway"

    async def fake_gateway(url, payload, tier=None):
        return N6_ANSWER

    monkeypatch.setattr(chat_module, "request_gateway", fake_gateway)
    with TestClient(create_app(settings)) as client:
        login = client.post("/api/v1/auth/guest-login")
        headers = {"Authorization": f"Bearer {login.json()['access_token']}"}
        yield client, headers


def test_chat_endpoint_applies_saved_halal_diet(halal_client):
    client, headers = halal_client
    put = client.put("/api/v1/profile/culture", headers=headers, json={"diet": ["halal"]})
    assert put.status_code == 200, put.text
    response = client.post("/api/v1/chat/send", headers=headers, json={"message": "今晚吃什么"})
    assert response.status_code == 200
    body = response.json()
    assert "排骨" not in body["content"]
    assert "番茄炒蛋" in body["content"] and "清真" in body["content"]


def test_chat_endpoint_without_diet_is_unchanged(halal_client):
    client, headers = halal_client
    response = client.post("/api/v1/chat/send", headers=headers, json={"message": "今晚吃什么"})
    assert response.status_code == 200
    assert "萝卜排骨汤" in response.json()["content"]
