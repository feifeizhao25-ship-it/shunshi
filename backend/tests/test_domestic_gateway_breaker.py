# -*- coding: utf-8 -*-
"""P0-01：模型调用熔断（开关默认关闭；httpx.MockTransport，没有调用任何真实模型）。"""
from __future__ import annotations

import asyncio
import os
import pathlib
import sys

import httpx
import pytest

BACKEND = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND))
SECRET = "s" * 48
os.environ.setdefault("SHUNSHI_JWT_SECRET", SECRET)
os.environ.setdefault("ADMIN_PASSWORD_HASH", "x")
os.environ.setdefault("ADMIN_JWT_SECRET", SECRET)

from app.llm import breaker as br  # noqa: E402
from app.llm import domestic_gateway as gw  # noqa: E402

ZH = [{"role": "user", "content": "最近总是睡不好"}]
EN = [
    {"role": "system", "content": "Always answer in clear, plain English."},
    {"role": "user", "content": "I sleep badly lately"},
]


class Clock:
    now = 1000.0

    def __call__(self):
        return self.now


@pytest.fixture()
def clock(monkeypatch):
    c = Clock()
    monkeypatch.setattr(gw, "breaker", br.Breaker(clock=c))
    return c


def _env(**extra):
    return {"SHUNSHI_DEEPSEEK_API_KEY": "k1", **extra}


def _client(handler):
    return httpx.AsyncClient(transport=httpx.MockTransport(handler))


def _ok():
    return httpx.Response(200, json={"choices": [{"message": {"role": "assistant", "content": "好的"}}]})


def run(messages, handler, env):
    return asyncio.run(gw.complete(messages, client=_client(handler), env=env))


def test_default_is_off_and_never_fast_fails(clock):
    assert br.enabled({}) is False
    calls = []

    def handler(request):
        calls.append(1)
        return httpx.Response(503)

    for _ in range(10):
        with pytest.raises(Exception) as info:
            run(ZH, handler, _env())
        assert not info.value.detail.get("circuit_open")
    assert len(calls) == 10 * 4


def test_opens_after_n_then_fast_fails_then_recovers(clock):
    env = _env(SHUNSHI_LLM_BREAKER_ENABLED="1", SHUNSHI_LLM_BREAKER_THRESHOLD="3", SHUNSHI_LLM_BREAKER_OPEN_SECONDS="20")
    state = {"up": False, "calls": 0}

    def handler(request):
        state["calls"] += 1
        return _ok() if state["up"] else httpx.Response(503)

    for _ in range(3):
        with pytest.raises(Exception) as info:
            run(ZH, handler, env)
        assert info.value.status_code == 502
    before = state["calls"]
    for _ in range(5):
        with pytest.raises(Exception) as info:
            run(ZH, handler, env)
        assert info.value.status_code == 503 and info.value.detail["circuit_open"] is True
        assert info.value.detail["code"] == "MODEL_UNAVAILABLE" and info.value.detail["retryable"] is True
    assert state["calls"] == before  # 快速失败：没有打上游

    clock.now += 21
    state["up"] = True
    assert run(ZH, handler, env) == "好的"
    assert run(ZH, handler, env) == "好的"


def test_fast_failure_message_follows_the_users_language(clock):
    env = _env(SHUNSHI_LLM_BREAKER_ENABLED="1", SHUNSHI_LLM_BREAKER_THRESHOLD="1")
    with pytest.raises(Exception):
        run(EN, lambda r: httpx.Response(500), env)
    with pytest.raises(Exception) as info:
        run(EN, lambda r: _ok(), env)
    assert info.value.detail["detail"] == "The AI service is temporarily unavailable. Please try again in a moment."
    with pytest.raises(Exception) as info:
        run(ZH, lambda r: _ok(), env)
    assert info.value.detail["detail"] == "模型暂时不可用，请稍后再试"


def test_failed_trial_reopens(clock):
    env = _env(SHUNSHI_LLM_BREAKER_ENABLED="1", SHUNSHI_LLM_BREAKER_THRESHOLD="2", SHUNSHI_LLM_BREAKER_OPEN_SECONDS="10")
    for _ in range(2):
        with pytest.raises(Exception):
            run(ZH, lambda r: httpx.Response(500), env)
    clock.now += 11
    with pytest.raises(Exception) as info:
        run(ZH, lambda r: httpx.Response(500), env)
    assert info.value.status_code == 502  # 试探请求真的打了上游并失败
    with pytest.raises(Exception) as info:
        run(ZH, lambda r: _ok(), env)
    assert info.value.status_code == 503 and info.value.detail["circuit_open"] is True


def test_auth_errors_and_empty_replies_do_not_trip_it(clock):
    env = _env(SHUNSHI_LLM_BREAKER_ENABLED="1", SHUNSHI_LLM_BREAKER_THRESHOLD="2")
    for _ in range(6):
        with pytest.raises(Exception) as info:
            run(ZH, lambda r: httpx.Response(401), env)
        assert info.value.status_code == 502
    empty = httpx.Response(200, json={"choices": [{"message": {"content": ""}}]})
    for _ in range(6):
        assert run(ZH, lambda r: empty, env)  # 返回「没有给出回答」的固定提示，不是失败


def test_success_resets_the_failure_count(clock):
    env = _env(SHUNSHI_LLM_BREAKER_ENABLED="1", SHUNSHI_LLM_BREAKER_THRESHOLD="3")
    for _ in range(2):
        with pytest.raises(Exception):
            run(ZH, lambda r: httpx.Response(503), env)
    assert run(ZH, lambda r: _ok(), env) == "好的"
    for _ in range(2):  # 又 2 次失败，未到 3 次，仍不熔断
        with pytest.raises(Exception) as info:
            run(ZH, lambda r: httpx.Response(503), env)
        assert info.value.status_code == 502
