"""国内默认识别走 MiniMax asr-1.0：请求构造、响应解析、降级与错误处理。"""
from __future__ import annotations

import io
import wave

import pytest

from app.services import domestic_speech
from app.services.speech_service import ASRError, SpeechService

SECRET = "super-secret-minimax-key"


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


class _CapturingSession:
    def __init__(self, response: _FakeResponse):
        self._response = response
        self.calls: list[tuple[str, dict]] = []

    async def __aenter__(self):
        return self

    async def __aexit__(self, *args):
        return False

    def post(self, url, **kwargs):
        self.calls.append((url, kwargs))
        return self._response


def _form_fields(form) -> dict[str, object]:
    fields: dict[str, object] = {}
    for field in getattr(form, "_fields", []):
        type_options = field[0]
        name = type_options.get("name")
        value = field[2]
        fields[name] = value
    return fields


@pytest.fixture
def minimax_env(monkeypatch):
    monkeypatch.setenv("MINIMAX_CN_API_KEY", SECRET)
    monkeypatch.delenv("SHUNSHI_ASR_PROVIDER", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_ASR_URL", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_ASR_MODEL", raising=False)
    monkeypatch.delenv("GLM_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_GLM_API_KEY", raising=False)
    monkeypatch.delenv("ZHIPU_API_KEY", raising=False)


def test_default_asr_provider_is_minimax(monkeypatch):
    monkeypatch.delenv("SHUNSHI_ASR_PROVIDER", raising=False)
    assert domestic_speech.asr_provider() == "minimax"
    monkeypatch.setenv("SHUNSHI_ASR_PROVIDER", "glm")
    assert domestic_speech.asr_provider() == "glm"
    monkeypatch.setenv("SHUNSHI_ASR_PROVIDER", "unknown")
    assert domestic_speech.asr_provider() == "minimax"


def test_minimax_asr_default_url_and_host_lock():
    assert domestic_speech.DEFAULT_MINIMAX_ASR_URL == "https://api.minimaxi.com/v1/speech_to_text"
    assert domestic_speech._host_ok(domestic_speech.DEFAULT_MINIMAX_ASR_URL, domestic_speech.MINIMAX_HOSTS)
    assert domestic_speech._host_ok("https://api.minimax.cn/v1/speech_to_text", domestic_speech.MINIMAX_HOSTS)
    assert not domestic_speech._host_ok("https://api.minimax.io/v1/speech_to_text", domestic_speech.MINIMAX_HOSTS)


@pytest.mark.asyncio
async def test_minimax_asr_builds_multipart_request(monkeypatch, minimax_env):
    session = _CapturingSession(_FakeResponse(200, {"text": "今日小雪，宜早睡。", "duration": 1.25}))
    monkeypatch.setattr(domestic_speech.aiohttp, "ClientSession", lambda: session)

    hit = await domestic_speech.transcribe_minimax(_wav_bytes(), "voice.wav")

    assert hit is not None
    assert hit.text == "今日小雪，宜早睡。"
    assert hit.model == "asr-1.0"
    assert hit.duration_ms == 1250
    assert len(session.calls) == 1
    url, kwargs = session.calls[0]
    assert url == "https://api.minimaxi.com/v1/speech_to_text"
    headers = kwargs["headers"]
    assert headers["Authorization"] == f"Bearer {SECRET}"
    assert headers["language"] == "zh"
    fields = _form_fields(kwargs["data"])
    assert fields["model"] == "asr-1.0"
    assert fields["file"] == _wav_bytes()
    assert SECRET not in str(fields)


@pytest.mark.asyncio
async def test_minimax_asr_url_can_be_overridden(monkeypatch, minimax_env):
    monkeypatch.setenv("SHUNSHI_MINIMAX_ASR_URL", "https://api.minimax.cn/v1/speech_to_text")
    session = _CapturingSession(_FakeResponse(200, {"text": "立冬", "duration": 0.8}))
    monkeypatch.setattr(domestic_speech.aiohttp, "ClientSession", lambda: session)
    hit = await domestic_speech.transcribe_minimax(_wav_bytes(), "voice.wav")
    assert hit is not None and hit.text == "立冬"
    assert session.calls[0][0] == "https://api.minimax.cn/v1/speech_to_text"


@pytest.mark.asyncio
async def test_minimax_asr_rejects_foreign_host(monkeypatch, minimax_env):
    monkeypatch.setenv("SHUNSHI_MINIMAX_ASR_URL", "https://api.minimax.io/v1/speech_to_text")
    called = {"n": 0}

    def boom():
        called["n"] += 1
        raise AssertionError("境外地址不得发起请求")

    monkeypatch.setattr(domestic_speech.aiohttp, "ClientSession", boom)
    assert await domestic_speech.transcribe_minimax(_wav_bytes(), "voice.wav") is None
    assert called["n"] == 0


@pytest.mark.asyncio
async def test_minimax_asr_parses_empty_and_invalid_payload(monkeypatch, minimax_env):
    monkeypatch.setattr(
        domestic_speech.aiohttp,
        "ClientSession",
        lambda: _CapturingSession(_FakeResponse(200, {"text": "  ", "duration": 1})),
    )
    with pytest.raises(domestic_speech.AsrNoSpeechError, match="未检测到有效语音"):
        await domestic_speech.transcribe_minimax(_wav_bytes(), "voice.wav")

    monkeypatch.setattr(
        domestic_speech.aiohttp,
        "ClientSession",
        lambda: _CapturingSession(_FakeResponse(200, {"duration": 1})),
    )
    assert await domestic_speech.transcribe_minimax(_wav_bytes(), "voice.wav") is None


@pytest.mark.asyncio
async def test_minimax_asr_http_error_returns_none_without_leaking_key(monkeypatch, minimax_env, caplog):
    monkeypatch.setattr(
        domestic_speech.aiohttp,
        "ClientSession",
        lambda: _CapturingSession(_FakeResponse(500, {"error": "upstream"})),
    )
    assert await domestic_speech.transcribe_minimax(_wav_bytes(), "voice.wav") is None
    joined = " ".join(r.getMessage() for r in caplog.records)
    assert SECRET not in joined
    assert "MINIMAX_CN_API_KEY" not in joined


@pytest.mark.asyncio
@pytest.mark.parametrize("status,payload", [(429, {}), (402, {}), (400, {"code": "1008"})])
async def test_minimax_asr_quota_raises_chinese_busy(monkeypatch, minimax_env, status, payload):
    monkeypatch.setattr(
        domestic_speech.aiohttp,
        "ClientSession",
        lambda: _CapturingSession(_FakeResponse(status, payload)),
    )
    with pytest.raises(domestic_speech.AsrQuotaOrBusyError) as exc:
        await domestic_speech.transcribe_minimax(_wav_bytes(), "voice.wav")
    assert "额度不足" in str(exc.value)
    assert SECRET not in str(exc.value)


@pytest.mark.asyncio
async def test_domestic_default_prefers_minimax_over_glm(monkeypatch, minimax_env):
    monkeypatch.setenv("GLM_API_KEY", "super-secret-glm-key")
    called = {"glm": 0}

    async def fake_minimax(*_a, **_k):
        return domestic_speech.DomesticAsrHit(text="小雪快乐", model="asr-1.0", duration_ms=900)

    async def fake_glm(*_a, **_k):
        called["glm"] += 1
        return "不该走到智谱"

    monkeypatch.setattr(domestic_speech, "transcribe_minimax", fake_minimax)
    monkeypatch.setattr(domestic_speech, "transcribe_glm", fake_glm)
    hit = await domestic_speech.transcribe_domestic(_wav_bytes(), "voice.wav")
    assert hit is not None
    assert hit.text == "小雪快乐"
    assert hit.model == "asr-1.0"
    assert called["glm"] == 0


@pytest.mark.asyncio
async def test_domestic_falls_back_to_glm_when_minimax_fails(monkeypatch, minimax_env):
    monkeypatch.setenv("GLM_API_KEY", "super-secret-glm-key")

    async def fake_minimax(*_a, **_k):
        return None

    async def fake_glm(*_a, **_k):
        return "霜降注意保暖"

    monkeypatch.setattr(domestic_speech, "transcribe_minimax", fake_minimax)
    monkeypatch.setattr(domestic_speech, "transcribe_glm", fake_glm)
    hit = await domestic_speech.transcribe_domestic(_wav_bytes(), "voice.wav")
    assert hit is not None
    assert hit.text == "霜降注意保暖"
    assert hit.model == "glm-asr-2512"


@pytest.mark.asyncio
async def test_speech_service_uses_minimax_by_default(monkeypatch, minimax_env):
    async def fake_domestic(*_a, **_k):
        return domestic_speech.DomesticAsrHit(text="今晚早点休息", model="asr-1.0", duration_ms=1100)

    monkeypatch.setattr("app.services.domestic_speech.transcribe_domestic", fake_domestic)
    result = await SpeechService(api_key="").speech_to_text(_wav_bytes(), filename="voice.wav")
    assert result.text == "今晚早点休息"
    assert result.model == "asr-1.0"
    assert result.duration_ms == 1100
    assert result.language == "zh"


@pytest.mark.asyncio
async def test_speech_service_english_skips_domestic_minimax(monkeypatch, minimax_env):
    called = {"n": 0}

    async def fake_domestic(*_a, **_k):
        called["n"] += 1
        return domestic_speech.DomesticAsrHit(text="should-not-run", model="asr-1.0")

    monkeypatch.setattr("app.services.domestic_speech.transcribe_domestic", fake_domestic)
    with pytest.raises(ASRError):
        await SpeechService(api_key="").speech_to_text(_wav_bytes(), filename="voice.wav", language="en")
    assert called["n"] == 0


@pytest.mark.asyncio
async def test_unconfigured_minimax_returns_none(monkeypatch):
    monkeypatch.delenv("MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("MINIMAX_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_API_KEY", raising=False)
    assert await domestic_speech.transcribe_minimax(_wav_bytes(), "voice.wav") is None
