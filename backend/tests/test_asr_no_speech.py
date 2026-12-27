"""Silent audio must stop at MiniMax and never fall through to GLM."""
from __future__ import annotations

import io
import wave

import pytest

from app.services import domestic_speech
from app.services.speech_service import ASRError, SpeechService


def _wav_bytes(seconds: float = 0.4, rate: int = 16000) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        wf.writeframes(b"\x00\x00" * int(seconds * rate))
    return buf.getvalue()


@pytest.fixture
def minimax_env(monkeypatch):
    monkeypatch.setenv("MINIMAX_CN_API_KEY", "super-secret-minimax-key")
    monkeypatch.setenv("GLM_API_KEY", "super-secret-glm-key")
    monkeypatch.delenv("SHUNSHI_ASR_PROVIDER", raising=False)


@pytest.mark.asyncio
async def test_silent_minimax_does_not_call_glm(monkeypatch, minimax_env):
    called = {"glm": 0}

    async def fake_minimax(*_a, **_k):
        raise domestic_speech.AsrNoSpeechError(domestic_speech.NO_SPEECH_MESSAGE)

    async def fake_glm(*_a, **_k):
        called["glm"] += 1
        return "不该走到智谱"

    monkeypatch.setattr(domestic_speech, "transcribe_minimax", fake_minimax)
    monkeypatch.setattr(domestic_speech, "transcribe_glm", fake_glm)
    with pytest.raises(domestic_speech.AsrNoSpeechError, match="未检测到有效语音"):
        await domestic_speech.transcribe_domestic(_wav_bytes(), "voice.wav")
    assert called["glm"] == 0


@pytest.mark.asyncio
async def test_speech_service_silent_audio_returns_chinese_prompt(monkeypatch, minimax_env):
    called = {"glm": 0}

    async def fake_minimax(*_a, **_k):
        raise domestic_speech.AsrNoSpeechError(domestic_speech.NO_SPEECH_MESSAGE)

    async def fake_glm(*_a, **_k):
        called["glm"] += 1
        return "不该走到智谱"

    monkeypatch.setattr(domestic_speech, "transcribe_minimax", fake_minimax)
    monkeypatch.setattr(domestic_speech, "transcribe_glm", fake_glm)
    with pytest.raises(ASRError, match="未检测到有效语音，请重试"):
        await SpeechService(api_key="").speech_to_text(_wav_bytes(), filename="voice.wav")
    assert called["glm"] == 0
