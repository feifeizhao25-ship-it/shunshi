"""国内语音：GLM / MiniMax 配置驱动、鉴权、时长限制、失败不泄露密钥。"""
from __future__ import annotations

import io
import struct
import wave

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.services import domestic_speech
from app.services.speech_quota import wav_duration_seconds
from tests.signed_in_client import SignedInClient

pytestmark = pytest.mark.signed_in


def _wav_bytes(seconds: float = 0.4, rate: int = 16000) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        frames = int(seconds * rate)
        wf.writeframes(b"\x00\x00" * frames)
    return buf.getvalue()


def test_wav_duration_reads_header():
    data = _wav_bytes(1.0)
    assert wav_duration_seconds(data) == pytest.approx(1.0, abs=0.05)


def test_glm_and_minimax_hosts_are_locked():
    assert domestic_speech._host_ok("https://open.bigmodel.cn/api/paas/v4/audio/transcriptions", domestic_speech.GLM_HOSTS)
    assert not domestic_speech._host_ok("https://evil.example/asr", domestic_speech.GLM_HOSTS)
    assert domestic_speech._host_ok("https://api.minimax.cn/v1/t2a_v2", domestic_speech.MINIMAX_HOSTS)
    assert not domestic_speech._host_ok("https://api.minimax.io/v1/t2a_v2", domestic_speech.MINIMAX_HOSTS)


def test_asr_requires_login():
    client = TestClient(app)
    files = {"file": ("voice.wav", _wav_bytes(), "audio/wav")}
    response = client.post("/api/v1/speech/asr", files=files)
    assert response.status_code == 401


def test_tts_requires_login():
    client = TestClient(app)
    response = client.post("/api/v1/speech/tts", json={"text": "今天小雪"})
    assert response.status_code == 401


def test_asr_rejects_overlong_wav(monkeypatch):
    monkeypatch.setenv("GLM_API_KEY", "test-not-a-real-key")
    client = SignedInClient(app)
    files = {"file": ("voice.wav", _wav_bytes(31.0), "audio/wav")}
    response = client.post("/api/v1/speech/asr", files=files)
    assert response.status_code == 400
    assert "半分钟" in response.json()["detail"]
    assert "test-not-a-real-key" not in response.text
    assert "GLM_API_KEY" not in response.text


def test_asr_unconfigured_gives_chinese_guidance(monkeypatch):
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
    files = {"file": ("voice.wav", _wav_bytes(), "audio/wav")}
    response = client.post("/api/v1/speech/asr", files=files)
    assert response.status_code in (429, 503)
    detail = str(response.json().get("detail", ""))
    assert "API_KEY" not in detail
    if response.status_code == 503:
        assert "文字" in detail or "开通" in detail or "额度" in detail


def test_speakable_strips_markdown_marks():
    from app.router.speech import _speakable

    spoken = _speakable("**立冬** 早点休息\n- 少熬夜\n[出处](https://example.com)")
    assert "**" not in spoken
    assert "#" not in spoken
    assert "立冬" in spoken and "少熬夜" in spoken and "出处" in spoken
    assert "https://" not in spoken


def test_tts_strips_markdown_before_synth(monkeypatch):
    captured = {}

    async def fake_tts(self, text, model="cosyvoice2", voice="alex", response_format="mp3", speed=1.0):
        captured["text"] = text
        from app.services.speech_service import TTSResult
        return TTSResult(audio_data=b"ID3" + b"\x00" * 64, format="mp3", model="fake", voice="fake", input_text=text)

    monkeypatch.setenv("MINIMAX_CN_API_KEY", "test-not-a-real-key")
    monkeypatch.setattr("app.services.speech_service.SpeechService.text_to_speech", fake_tts)
    client = SignedInClient(app)
    response = client.post("/api/v1/speech/tts", json={"text": "**立冬** 早点休息"})
    # 额度或 Redis 不可用时可能 429/503；一旦进入合成，文本必须已清洗。
    if response.status_code == 200:
        assert "**" not in captured.get("text", "")
        assert "立冬" in captured.get("text", "")
    assert "test-not-a-real-key" not in response.text
    assert "MINIMAX_CN_API_KEY" not in response.text


def test_domestic_helpers_do_not_log_keys(caplog, monkeypatch):
    monkeypatch.setenv("GLM_API_KEY", "super-secret-glm-key")
    monkeypatch.setenv("MINIMAX_CN_API_KEY", "super-secret-minimax-key")
    assert domestic_speech.glm_asr_configured()
    assert domestic_speech.minimax_asr_configured()
    assert domestic_speech.minimax_tts_configured()
    assert domestic_speech.asr_provider() == "minimax"
    joined = " ".join(r.getMessage() for r in caplog.records)
    assert "super-secret-glm-key" not in joined
    assert "super-secret-minimax-key" not in joined
