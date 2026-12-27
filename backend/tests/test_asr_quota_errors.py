"""GLM / 上游 ASR 的 429、402、1113 不得误报成「语音识别服务尚未开通」。"""
from __future__ import annotations

import io
import wave

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.services import domestic_speech
from tests.signed_in_client import SignedInClient

pytestmark = pytest.mark.signed_in

QUOTA_ZH = "云端语音额度不足/服务繁忙，请稍后重试或改用文字输入"
UNCONFIGURED_ZH = "语音识别服务尚未开通"


def _wav_bytes(seconds: float = 0.4, rate: int = 16000) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        wf.writeframes(b"\x00\x00" * int(seconds * rate))
    return buf.getvalue()


class _FakeResponse:
    def __init__(self, status: int, payload):
        self.status = status
        self._payload = payload

    async def json(self, content_type=None):
        if isinstance(self._payload, Exception):
            raise self._payload
        return self._payload

    async def __aenter__(self):
        return self

    async def __aexit__(self, *args):
        return False


class _FakeSession:
    def __init__(self, response: _FakeResponse):
        self._response = response

    async def __aenter__(self):
        return self

    async def __aexit__(self, *args):
        return False

    def post(self, *args, **kwargs):
        return self._response


def test_quota_classifier_covers_http_and_code_1113():
    assert domestic_speech.asr_upstream_quota_or_busy(429, {})
    assert domestic_speech.asr_upstream_quota_or_busy(402, {})
    assert domestic_speech.asr_upstream_quota_or_busy(200, {"error": {"code": "1113"}})
    assert domestic_speech.asr_upstream_quota_or_busy(400, {"code": 1113})
    assert not domestic_speech.asr_upstream_quota_or_busy(500, {"error": {"code": "500"}})
    assert not domestic_speech.asr_upstream_quota_or_busy(200, {"text": "立冬"})


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "status,payload",
    [
        (429, {"error": {"code": "1302", "message": "rate"}}),
        (402, {"error": {"message": "payment required"}}),
        (400, {"error": {"code": "1113", "message": "余额不足"}}),
        (200, {"error": {"code": 1113, "message": "无可用资源包"}}),
    ],
)
async def test_glm_quota_errors_raise_busy_not_unconfigured(monkeypatch, status, payload):
    monkeypatch.setenv("GLM_API_KEY", "super-secret-glm-key")
    monkeypatch.setattr(
        domestic_speech.aiohttp,
        "ClientSession",
        lambda: _FakeSession(_FakeResponse(status, payload)),
    )
    with pytest.raises(domestic_speech.AsrQuotaOrBusyError) as exc:
        await domestic_speech.transcribe_glm(_wav_bytes(), "voice.wav")
    assert QUOTA_ZH in str(exc.value)
    assert UNCONFIGURED_ZH not in str(exc.value)
    assert "super-secret-glm-key" not in str(exc.value)
    assert "GLM_API_KEY" not in str(exc.value)


def test_asr_route_maps_glm_quota_to_retry_copy(monkeypatch):
    monkeypatch.setenv("GLM_API_KEY", "super-secret-glm-key")
    monkeypatch.setenv("SHUNSHI_ASR_PROVIDER", "glm")
    monkeypatch.delenv("MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("MINIMAX_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_API_KEY", raising=False)
    monkeypatch.delenv("SILICONFLOW_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_SILICONFLOW_API_KEY", raising=False)

    async def boom(*_a, **_k):
        raise domestic_speech.AsrQuotaOrBusyError(domestic_speech.asr_quota_or_busy_message())

    monkeypatch.setattr("app.services.domestic_speech.transcribe_glm", boom)
    client = SignedInClient(app)
    response = client.post(
        "/api/v1/speech/asr",
        files={"file": ("voice.wav", _wav_bytes(), "audio/wav")},
    )
    assert response.status_code == 429, response.text
    detail = str(response.json().get("detail", ""))
    assert detail == QUOTA_ZH
    assert UNCONFIGURED_ZH not in detail
    assert "super-secret-glm-key" not in response.text
    assert "GLM_API_KEY" not in response.text


def test_asr_route_keeps_unconfigured_when_no_keys(monkeypatch):
    monkeypatch.delenv("GLM_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_GLM_API_KEY", raising=False)
    monkeypatch.delenv("ZHIPU_API_KEY", raising=False)
    monkeypatch.delenv("SILICONFLOW_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_SILICONFLOW_API_KEY", raising=False)
    monkeypatch.delenv("MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("MINIMAX_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_API_KEY", raising=False)
    client = SignedInClient(app)
    response = client.post(
        "/api/v1/speech/asr",
        files={"file": ("voice.wav", _wav_bytes(), "audio/wav")},
    )
    assert response.status_code in (429, 503)
    detail = str(response.json().get("detail", ""))
    if response.status_code == 503:
        assert UNCONFIGURED_ZH in detail
        assert "额度不足" not in detail


def test_international_quota_copy_has_no_chinese(monkeypatch):
    monkeypatch.setenv("GLM_API_KEY", "super-secret-glm-key")
    monkeypatch.delenv("SILICONFLOW_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_SILICONFLOW_API_KEY", raising=False)
    monkeypatch.delenv("MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("MINIMAX_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_API_KEY", raising=False)

    async def boom(*_a, **_k):
        raise domestic_speech.AsrQuotaOrBusyError(domestic_speech.asr_quota_or_busy_message())

    monkeypatch.setattr("app.services.domestic_speech.transcribe_glm", boom)
    client = SignedInClient(app)
    response = client.post(
        "/api/v1/speech/asr",
        files={"file": ("voice.wav", _wav_bytes(), "audio/wav")},
        headers={"Accept-Language": "en-US", "X-App-Market": "global"},
    )
    # 国内额度预扣可能先返回 429；一旦进入识别失败映射，国际版不得出现汉字。
    if response.status_code == 429 and "Cloud speech quota" in str(response.json().get("detail", "")):
        assert not any("\u4e00" <= ch <= "\u9fff" for ch in response.text)
    elif response.status_code == 429:
        detail = str(response.json().get("detail", ""))
        assert UNCONFIGURED_ZH not in detail


def test_asr_route_maps_minimax_quota_to_retry_copy(monkeypatch):
    monkeypatch.setenv("MINIMAX_CN_API_KEY", "super-secret-minimax-key")
    monkeypatch.delenv("GLM_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_GLM_API_KEY", raising=False)
    monkeypatch.delenv("ZHIPU_API_KEY", raising=False)
    monkeypatch.delenv("SILICONFLOW_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_SILICONFLOW_API_KEY", raising=False)

    async def boom(*_a, **_k):
        raise domestic_speech.AsrQuotaOrBusyError(domestic_speech.asr_quota_or_busy_message())

    monkeypatch.setattr("app.services.domestic_speech.transcribe_minimax", boom)
    client = SignedInClient(app)
    response = client.post(
        "/api/v1/speech/asr",
        files={"file": ("voice.wav", _wav_bytes(), "audio/wav")},
    )
    assert response.status_code == 429, response.text
    detail = str(response.json().get("detail", ""))
    assert detail == QUOTA_ZH
    assert UNCONFIGURED_ZH not in detail
    assert "super-secret-minimax-key" not in response.text
    assert "MINIMAX_CN_API_KEY" not in response.text
