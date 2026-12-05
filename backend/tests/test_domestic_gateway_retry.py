# -*- coding: utf-8 -*-
"""P0-01：模型上游一次断连不能直接变成用户侧失败（只用 httpx.MockTransport，没有调用任何真实模型）。

验收（诊断报告 2.4）：注入 30% 连接失败时，用户侧失败率低于 2%；失败时有明确、可重试的提示。
"""
from __future__ import annotations

import asyncio
import json
import os
import pathlib
import random
import sys

import httpx
import pytest

BACKEND = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND))

SECRET = "s" * 48
os.environ.setdefault("SHUNSHI_JWT_SECRET", SECRET)
os.environ.setdefault("ADMIN_PASSWORD_HASH", "x")
os.environ.setdefault("ADMIN_JWT_SECRET", SECRET)

from app.llm import domestic_gateway as gw  # noqa: E402

ZH = [{"role": "user", "content": "最近总是睡不好"}]
EN = [
    {"role": "system", "content": "Always answer in clear, plain English."},
    {"role": "user", "content": "I sleep badly lately"},
]
ENV = {"SHUNSHI_DEEPSEEK_API_KEY": "k1"}


def _client(handler):
    return httpx.AsyncClient(transport=httpx.MockTransport(handler))


def _ok(text="早点放下手机"):
    return httpx.Response(200, json={"choices": [{"message": {"role": "assistant", "content": text}}]})


def test_policy_has_a_floor_of_two_retries_and_no_wait_under_pytest():
    retries, base, cap, budget = gw.retry_policy({"SHUNSHI_LLM_MAX_RETRIES": "0"})
    assert retries == 2 and base == 0.0 and cap == 8.0 and budget == 45.0
    assert gw.retry_policy({})[0] == 3
    assert gw.retry_policy({"SHUNSHI_LLM_RETRY_BASE_SECONDS": "x"})[1] == 0.0  # 非法值回到缺省
    assert all(gw.is_transient_status(c) for c in (408, 409, 425, 429, 500, 502, 503, 504))
    assert not any(gw.is_transient_status(c) for c in (200, 400, 401, 403, 404, 422))


def test_transient_failures_are_retried_on_the_same_provider_then_succeed():
    calls = []

    def handler(request):
        calls.append(request.url.host)
        if len(calls) == 1:
            raise httpx.ConnectError("boom")
        if len(calls) == 2:
            return httpx.Response(503)
        if len(calls) == 3:
            return httpx.Response(429)
        return _ok()

    text = asyncio.run(gw.complete(ZH, client=_client(handler), env=ENV))
    assert text == "早点放下手机"
    assert calls == ["api.deepseek.com"] * 4


def test_non_transient_4xx_is_not_retried():
    for code in (400, 401, 403, 404, 422):
        calls = []

        def handler(request, code=code):
            calls.append(1)
            return httpx.Response(code, text="provider body")

        with pytest.raises(Exception) as info:
            asyncio.run(gw.complete(ZH, client=_client(handler), env=ENV))
        assert info.value.status_code == 502
        assert len(calls) == 1, code


def test_retries_run_out_before_the_next_provider_is_tried():
    hosts = []

    def handler(request):
        hosts.append(request.url.host)
        return httpx.Response(503) if request.url.host == "api.deepseek.com" else _ok("备用供应商的回答")

    env = {"SHUNSHI_DEEPSEEK_API_KEY": "k1", "SHUNSHI_SILICONFLOW_API_KEY": "k2"}
    assert asyncio.run(gw.complete(ZH, client=_client(handler), env=env)) == "备用供应商的回答"
    assert hosts == ["api.deepseek.com"] * 4 + ["api.siliconflow.cn"]


@pytest.mark.parametrize("messages, language", [(ZH, "zh"), (EN, "en")])
def test_upstream_down_is_a_clear_retryable_error_in_the_users_language(messages, language):
    def handler(request):
        return httpx.Response(500, text="internal secret stack trace")

    with pytest.raises(Exception) as info:
        asyncio.run(gw.complete(messages, client=_client(handler), env=ENV))
    detail = info.value.detail
    assert info.value.status_code == 502
    assert detail["code"] == "MODEL_UNAVAILABLE" and detail["retryable"] is True
    assert "stack trace" not in json.dumps(detail)
    if language == "en":
        assert detail["detail"] == "The AI service is temporarily unavailable. Please try again in a moment."
        assert not any("\u4e00" <= ch <= "\u9fff" for ch in detail["detail"])
    else:
        assert detail["detail"] == "模型暂时不可用，请稍后再试"


def test_retry_stops_at_the_time_budget():
    calls = []

    def handler(request):
        calls.append(1)
        return httpx.Response(503)

    env = {**ENV, "SHUNSHI_LLM_RETRY_BASE_SECONDS": "5", "SHUNSHI_LLM_RETRY_BUDGET_SECONDS": "1"}
    with pytest.raises(Exception):
        asyncio.run(gw.complete(ZH, client=_client(handler), env=env))
    assert len(calls) == 1  # 第一次退避（约 5 秒）就超过 1 秒预算，不再重试


@pytest.mark.parametrize("messages", [ZH, EN])
def test_30_percent_injected_failures_stay_under_2_percent_for_the_user(messages):
    rng = random.Random(20261205)
    upstream = {"calls": 0}

    def handler(request):
        upstream["calls"] += 1
        r = rng.random()
        if r < 0.15:
            raise httpx.ConnectError("injected connection failure")
        if r < 0.30:
            return httpx.Response(503)
        return _ok("可用回答")

    async def run():
        client = _client(handler)
        failed = 0
        n = 1000
        for _ in range(n):
            try:
                await gw.complete(messages, client=client, env=ENV)
            except Exception:
                failed += 1
        await client.aclose()
        return failed, n

    failed, n = asyncio.run(run())
    assert upstream["calls"] > n  # 确实重试了
    assert failed / n < 0.02, f"{failed}/{n}"

    # 对照：没有重试时（同一份随机序列的第一次尝试）约 30% 会失败。
    rng2 = random.Random(20261205)
    first_try_failures = sum(1 for _ in range(n) if rng2.random() < 0.30)
    assert first_try_failures / n > 0.2
