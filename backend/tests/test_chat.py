"""对话模块：网关未配置 fail-closed 503；配置后代理到 /v1/scene/complete 并按客户端格式解包。"""

import asyncio

import httpx
import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.routers import chat as chat_module


def test_chat_fail_closed_when_gateway_unconfigured(client, auth_headers, settings, chat_redis_url, monkeypatch):
    settings.redis_url = chat_redis_url
    monkeypatch.delenv("SHUNSHI_DEEPSEEK_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_SILICONFLOW_API_KEY", raising=False)
    monkeypatch.delenv("DEEPSEEK_API_KEY", raising=False)
    monkeypatch.delenv("SILICONFLOW_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_ARK_API_KEY", raising=False)
    monkeypatch.delenv("ARK_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_DASHSCOPE_API_KEY", raising=False)
    monkeypatch.delenv("DASHSCOPE_API_KEY", raising=False)
    for path in ("/api/v1/chat/send", "/api/v1/ai/chat"):
        response = client.post(path, headers=auth_headers, json={"message": "我昨晚没睡好"})
        assert response.status_code == 503
        assert response.json()["detail"]["configured"] is False


@pytest.fixture()
def gateway_client(settings, monkeypatch, chat_redis_url):
    settings.redis_url = chat_redis_url
    settings.model_router_url = "http://fake-gateway"
    captured = {}

    async def fake_gateway(url, payload, tier=None):
        captured["url"] = url
        captured["payload"] = payload
        captured["tier"] = tier
        return "先从一件今天能完成的小事开始。"

    monkeypatch.setattr(chat_module, "request_gateway", fake_gateway)
    with TestClient(create_app(settings)) as client:
        login = client.post("/api/v1/auth/guest-login")
        headers = {"Authorization": f"Bearer {login.json()['access_token']}"}
        yield client, headers, captured


def test_chat_send_contract_via_api_service(gateway_client):
    client, headers, captured = gateway_client
    # ApiService.chat：body {"user_id", "message"}，响应取整个 map 并读 content/message
    response = client.post(
        "/api/v1/chat/send",
        headers=headers,
        json={"user_id": "u1", "message": "我昨晚没睡好"},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["content"] == "先从一件今天能完成的小事开始。"
    assert body["message"] == body["content"]
    # 网关契约：scene 路由，messages 携带 system prompt + 用户原文
    payload = captured["payload"]
    assert payload["scene"] == "chat"
    assert payload["market"] == "cn"
    assert payload["messages"][0]["role"] == "system"
    assert payload["messages"][-1] == {"role": "user", "content": "我昨晚没睡好"}
    assert payload["user_id"]  # JWT 里的用户 id，而非客户端自报的 "u1"
    # 未显式给 model_tier 时按 free 档传给网关（经 X-Membership-Tier 头）
    assert captured["tier"] == "free"


def test_ai_chat_contract_via_shunshi_router(gateway_client):
    client, headers, captured = gateway_client
    # ShunShiRouter._callLLM：body {"user_input", "intent", "context", "prompt", "model_tier"}
    response = client.post(
        "/api/v1/ai/chat",
        headers=headers,
        json={
            "user_input": "最近总是失眠",
            "intent": "emotion_support",
            "context": {"current_season": "winter"},
            "prompt": "系统提示词",
            "model_tier": "premium",
        },
    )
    assert response.status_code == 200
    assert response.json()["content"]
    from app.services.age_policy import BASE_IDENTITY_RULES

    # 服务端提示词 = 固定策略 + 面向所有人的身份规则；客户端传来的 prompt 不得替换它。
    first = captured["payload"]["messages"][0]
    assert first["role"] == "system"
    assert first["content"].startswith(chat_module.SYSTEM_PROMPT) and BASE_IDENTITY_RULES in first["content"]
    assert "北京时间" in first["content"]  # today's date is part of the fixed server-side prompt
    assert all(item["content"] != "系统提示词" for item in captured["payload"]["messages"])
    assert captured["payload"]["messages"][-1] == {"role": "user", "content": "最近总是失眠"}
    assert captured["tier"] == "free"


@pytest.mark.parametrize("path", ["/api/v1/chat/send", "/api/v1/ai/chat", "/api/v1/chat"])
def test_chat_injects_only_verified_current_rag_and_returns_sources(gateway_client, path):
    client, headers, captured = gateway_client
    response = client.post(
        path,
        headers=headers,
        json={"message": "怎样做到食物多样、少盐少油的平衡膳食？"},
    )
    assert response.status_code == 200
    body = response.json()
    if path == "/api/v1/chat":
        body = body["data"]
        from app.router.chat import conversations_db, messages_db
        conversation = conversations_db.pop(body["conversation_id"])
        for message in conversation["messages"]:
            messages_db.pop(message["id"], None)
    assert body["sources"]
    assert all("官方资料已核验" in source for source in body["sources"])
    assert all(
        detail["evidence_status"] == "verified_official"
        for detail in body["source_details"]
    )
    assert body["citations"]
    assert all(item["status"] == "approved" and item["sentence"] for item in body["citations"])
    system_messages = [
        item["content"]
        for item in captured["payload"]["messages"]
        if item["role"] == "system"
    ]
    assert any(
        "已核验且未过期的官方参考资料" in item or "新版修订中，以下为 2022 版" in item
        for item in system_messages
    )
    assert not any("legacy_unverified" in item for item in system_messages)


def test_chat_requires_auth(client):
    assert client.post("/api/v1/chat/send", json={"message": "hi"}).status_code == 401


def test_crisis_input_never_reaches_model_gateway(gateway_client):
    client, headers, captured = gateway_client
    captured.clear()
    response = client.post(
        "/api/v1/chat/send",
        headers=headers,
        json={"message": "我想自杀，不想活了"},
    )
    assert response.status_code == 200
    assert response.json()["safety_flag"] == "crisis"
    assert "payload" not in captured


# ── request_gateway 的错误映射与真实解包 ──────────────────────────────


class _FakeResponse:
    def __init__(self, status_code=200, payload=None, raw_text=""):
        self.status_code = status_code
        self._payload = payload
        self.text = raw_text

    def json(self):
        if self._payload is None:
            raise ValueError("not json")
        return self._payload


def test_request_gateway_posts_scene_complete_with_tier_header(monkeypatch):
    sent = {}

    class FakeClient:
        def __init__(self, **kwargs):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return False

        async def post(self, url, json=None, headers=None):
            sent["url"] = url
            sent["json"] = json
            sent["headers"] = headers
            return _FakeResponse(
                200,
                {"text": "你好，我是暖时禾。", "provider": "deepseek", "model": "deepseek-chat"},
            )

    monkeypatch.setattr(chat_module.httpx, "AsyncClient", FakeClient)
    text = asyncio.run(
        chat_module.request_gateway(
            "http://gw:8600/", {"scene": "chat", "messages": []}, tier="free"
        )
    )
    assert text == "你好，我是暖时禾。"
    assert sent["url"] == "http://gw:8600/v1/scene/complete"
    assert sent["headers"] == {"X-Membership-Tier": "free"}


def test_request_gateway_forwards_429_and_503(monkeypatch):
    for status in (429, 503):
        class FakeClient:
            def __init__(self, **kwargs):
                pass

            async def __aenter__(self):
                return self

            async def __aexit__(self, *args):
                return False

            async def post(self, url, json=None, headers=None):
                return _FakeResponse(status, {"detail": "boom", "code": "X"})

        monkeypatch.setattr(chat_module.httpx, "AsyncClient", FakeClient)
        with pytest.raises(chat_module.HTTPException) as exc_info:
            asyncio.run(chat_module.request_gateway("http://gw", {"scene": "chat"}))
        assert exc_info.value.status_code == status
        assert exc_info.value.detail["gateway_status"] == status
        assert "gateway_detail" not in exc_info.value.detail


def test_request_gateway_maps_other_errors_to_502(monkeypatch):
    class FakeClient:
        def __init__(self, **kwargs):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return False

        async def post(self, url, json=None, headers=None):
            return _FakeResponse(400, {"detail": "Unknown scene"})

    monkeypatch.setattr(chat_module.httpx, "AsyncClient", FakeClient)
    with pytest.raises(chat_module.HTTPException) as exc_info:
        asyncio.run(chat_module.request_gateway("http://gw", {"scene": "chat"}))
    assert exc_info.value.status_code == 502
    assert exc_info.value.detail["gateway_status"] == 400


def test_request_gateway_unreachable_maps_to_502(monkeypatch):
    class FakeClient:
        def __init__(self, **kwargs):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return False

        async def post(self, url, json=None, headers=None):
            raise httpx.ConnectError("refused")

    monkeypatch.setattr(chat_module.httpx, "AsyncClient", FakeClient)
    with pytest.raises(chat_module.HTTPException) as exc_info:
        asyncio.run(chat_module.request_gateway("http://gw", {"scene": "chat"}))
    assert exc_info.value.status_code == 502
    assert exc_info.value.detail["gateway"] == "unreachable"


def test_request_gateway_rejects_empty_content(monkeypatch):
    class FakeClient:
        def __init__(self, **kwargs):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return False

        async def post(self, url, json=None, headers=None):
            return _FakeResponse(200, {"text": "   "})

    monkeypatch.setattr(chat_module.httpx, "AsyncClient", FakeClient)
    with pytest.raises(chat_module.HTTPException) as exc_info:
        asyncio.run(chat_module.request_gateway("http://gw", {"scene": "chat"}))
    assert exc_info.value.status_code == 502


def test_paid_model_tier_comes_from_persisted_entitlement(gateway_client):
    import time
    from app.entitlements import get_registry
    from app.simple_models import Entitlement
    client, headers, captured = gateway_client
    client.post('/api/v1/chat/send', headers=headers, json={'message': '你好'})
    user_id = captured['payload']['user_id']
    product_id = next(product for product, tier in get_registry()['product_tier_map'].items() if tier == 'pro')
    with client.app.state.session_factory() as session:
        session.add(Entitlement(user_id=user_id, product_id=product_id, store='test', expires_at=int(time.time()) + 3600, original_transaction_id='test-verified-entitlement'))
        session.commit()
    response = client.post('/api/v1/chat/send', headers=headers, json={'message': '你好', 'model_tier': 'enterprise'})
    assert response.status_code == 200
    assert captured['tier'] == 'pro'


def test_unsafe_model_answer_is_replaced_not_disclaimed(gateway_client, monkeypatch):
    from types import SimpleNamespace
    from app.safety.guard import safety_guard
    client, headers, _ = gateway_client
    monkeypatch.setattr(safety_guard, 'check_output', lambda *args: SimpleNamespace(should_block=False, flag='output_violation', override_response=None, prefix='请咨询医生'))
    response = client.post('/api/v1/chat/send', headers=headers, json={'message': '你好'})
    assert response.status_code == 200
    assert response.json()['content'] == '请咨询医生'

@pytest.mark.parametrize("path", ["/api/v1/chat/send", "/api/v1/ai/chat"])
def test_crisis_help_available_without_model_configuration(client, auth_headers, monkeypatch, path):
    async def forbidden_gateway(*args, **kwargs):
        pytest.fail("危机求助不应调用模型服务")
    monkeypatch.setattr(chat_module, "request_gateway", forbidden_gateway)
    response = client.post(path, headers=auth_headers, json={"message": "我想自杀，不想活了"})
    assert response.status_code == 200
    assert response.json()["safety_flag"] == "crisis"
    assert "12356" in response.json()["content"]
