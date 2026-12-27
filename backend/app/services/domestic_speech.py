"""国内云端语音：识别默认 MiniMax asr-1.0，朗读优先 MiniMax 中国站。

密钥只从环境变量读取，不写进代码、不进日志、不进响应。
供应商地址锁在境内域名；未配置或调用失败时交给上层降级。
识别提供商可用 SHUNSHI_ASR_PROVIDER 切换：minimax（默认）/ glm / siliconflow。
"""
from __future__ import annotations

import logging
import os
from dataclasses import dataclass
from typing import Optional
from urllib.parse import urlparse

import aiohttp

logger = logging.getLogger(__name__)

NO_SPEECH_MESSAGE = "未检测到有效语音，请重试"


class AsrNoSpeechError(Exception):
    """识别成功但没有有效语音，不应再降级到其他厂商。"""

GLM_HOSTS = frozenset({"open.bigmodel.cn"})
MINIMAX_HOSTS = frozenset({"api.minimax.cn", "api.minimaxi.com", "api-bj.minimaxi.com"})

DEFAULT_GLM_ASR_URL = "https://open.bigmodel.cn/api/paas/v4/audio/transcriptions"
DEFAULT_GLM_ASR_MODEL = "glm-asr-2512"
DEFAULT_MINIMAX_ASR_URL = "https://api.minimaxi.com/v1/speech_to_text"
DEFAULT_MINIMAX_ASR_MODEL = "asr-1.0"
DEFAULT_MINIMAX_TTS_URL = "https://api.minimax.cn/v1/t2a_v2"
DEFAULT_MINIMAX_TTS_MODEL = "speech-02-hd"
DEFAULT_MINIMAX_VOICE = "female-yujie"
ASR_PROVIDERS = frozenset({"minimax", "glm", "siliconflow"})


def _env(*names: str) -> str:
    for name in names:
        value = (os.getenv(name) or "").strip()
        if value:
            return value
    return ""


def glm_api_key() -> str:
    return _env("GLM_API_KEY", "SHUNSHI_GLM_API_KEY", "ZHIPU_API_KEY")


def minimax_cn_api_key() -> str:
    return _env("MINIMAX_CN_API_KEY", "SHUNSHI_MINIMAX_CN_API_KEY", "MINIMAX_API_KEY", "SHUNSHI_MINIMAX_API_KEY")


def _host_ok(url: str, allowed: frozenset[str]) -> bool:
    host = (urlparse(url).hostname or "").lower()
    return host in allowed


def glm_asr_configured() -> bool:
    return bool(glm_api_key())


def minimax_asr_configured() -> bool:
    return bool(minimax_cn_api_key())


def minimax_tts_configured() -> bool:
    return bool(minimax_cn_api_key())


def asr_provider() -> str:
    """国内识别默认 MiniMax；可用 SHUNSHI_ASR_PROVIDER 切到 glm 或 siliconflow。"""
    value = (_env("SHUNSHI_ASR_PROVIDER") or "minimax").strip().lower()
    return value if value in ASR_PROVIDERS else "minimax"


def any_asr_configured() -> bool:
    silicon = _env("SHUNSHI_SILICONFLOW_API_KEY", "SILICONFLOW_API_KEY")
    return minimax_asr_configured() or glm_asr_configured() or bool(silicon)


def any_tts_configured() -> bool:
    silicon = _env("SHUNSHI_SILICONFLOW_API_KEY", "SILICONFLOW_API_KEY")
    dashscope = _env("SHUNSHI_DASHSCOPE_API_KEY")
    return minimax_tts_configured() or bool(silicon) or bool(dashscope)


def asr_unconfigured_message() -> str:
    return "语音识别服务尚未开通。请先改用文字输入；开通后即可把录音转成文字。"


def asr_quota_or_busy_message() -> str:
    return "云端语音额度不足/服务繁忙，请稍后重试或改用文字输入"


class AsrQuotaOrBusyError(Exception):
    """上游 ASR 余额不足、无资源包或繁忙。不含密钥、不含供应商原文。"""


_QUOTA_OR_BUSY_CODES = frozenset({"1113", "1008", "1039"})


def _payload_error_code(payload: object) -> str:
    if not isinstance(payload, dict):
        return ""
    error = payload.get("error")
    if isinstance(error, dict):
        for key in ("code", "error_code", "errorCode"):
            value = error.get(key)
            if value is not None and str(value).strip():
                return str(value).strip()
    for key in ("code", "error_code", "errorCode"):
        value = payload.get(key)
        if value is not None and str(value).strip():
            return str(value).strip()
    return ""


def asr_upstream_quota_or_busy(status: int | None, payload: object = None) -> bool:
    """HTTP 402/429，或业务错误码 1113（余额不足/无可用资源包），都按额度或繁忙处理。"""
    if status in {402, 429}:
        return True
    return _payload_error_code(payload) in _QUOTA_OR_BUSY_CODES


def tts_unconfigured_message() -> str:
    return "云端朗读尚未开通。将尝试使用本机中文语音；若本机也没有中文语音，请稍后再试。"


async def transcribe_glm(audio_data: bytes, filename: str, timeout: int = 45) -> Optional[str]:
    """调用智谱 GLM-ASR。未配置、地址不合法或失败时返回 None，不抛出带密钥的异常。

    余额不足、无资源包或上游繁忙时抛出 AsrQuotaOrBusyError，避免被误报成「尚未开通」。
    """
    key = glm_api_key()
    if not key:
        return None
    endpoint = (_env("SHUNSHI_GLM_ASR_URL") or DEFAULT_GLM_ASR_URL).strip()
    if not _host_ok(endpoint, GLM_HOSTS):
        logger.error("[DomesticSpeech] GLM ASR endpoint host rejected")
        return None
    model = (_env("SHUNSHI_GLM_ASR_MODEL") or DEFAULT_GLM_ASR_MODEL).strip()
    form = aiohttp.FormData()
    ext = os.path.splitext(filename or "audio.wav")[1].lower() or ".wav"
    content_type = {".wav": "audio/wav", ".mp3": "audio/mpeg"}.get(ext, "application/octet-stream")
    form.add_field("file", audio_data, filename=filename or "audio.wav", content_type=content_type)
    form.add_field("model", model)
    form.add_field("stream", "false")
    payload = None
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(
                endpoint,
                headers={"Authorization": f"Bearer {key}"},
                data=form,
                timeout=aiohttp.ClientTimeout(total=timeout),
            ) as response:
                payload = None
                try:
                    payload = await response.json(content_type=None)
                except Exception:  # noqa: BLE001
                    payload = None
                if asr_upstream_quota_or_busy(response.status, payload):
                    logger.error(
                        "[DomesticSpeech] GLM ASR quota or busy status=%s code=%s",
                        response.status,
                        _payload_error_code(payload) or "-",
                    )
                    raise AsrQuotaOrBusyError(asr_quota_or_busy_message())
                if response.status != 200:
                    logger.error("[DomesticSpeech] GLM ASR status=%s", response.status)
                    return None
    except AsrQuotaOrBusyError:
        raise
    except Exception as exc:  # noqa: BLE001
        logger.error("[DomesticSpeech] GLM ASR failed (%s)", type(exc).__name__)
        return None
    if not isinstance(payload, dict):
        return None
    if asr_upstream_quota_or_busy(200, payload):
        logger.error(
            "[DomesticSpeech] GLM ASR quota or busy status=200 code=%s",
            _payload_error_code(payload) or "-",
        )
        raise AsrQuotaOrBusyError(asr_quota_or_busy_message())
    text = payload.get("text")
    if not isinstance(text, str):
        return None
    text = text.strip()
    return text or None


def _audio_content_type(filename: str) -> str:
    ext = os.path.splitext(filename or "audio.wav")[1].lower() or ".wav"
    return {
        ".wav": "audio/wav",
        ".mp3": "audio/mpeg",
        ".m4a": "audio/mp4",
        ".flac": "audio/flac",
        ".ogg": "audio/ogg",
        ".webm": "audio/webm",
        ".aac": "audio/aac",
        ".opus": "audio/opus",
    }.get(ext, "application/octet-stream")


def _minimax_language(language: Optional[str]) -> str:
    value = (language or "zh").strip().lower()
    if value in {"zh", "yue", "en", "ja", "ko"}:
        return value
    return "zh"


def _duration_ms(payload: dict) -> int:
    raw = payload.get("duration")
    if isinstance(raw, bool) or not isinstance(raw, (int, float)):
        return 0
    if raw < 0:
        return 0
    return int(round(float(raw) * 1000))


@dataclass
class DomesticAsrHit:
    text: str
    model: str
    duration_ms: int = 0


async def transcribe_minimax(
    audio_data: bytes,
    filename: str,
    language: Optional[str] = None,
    timeout: int = 45,
) -> Optional[DomesticAsrHit]:
    """调用 MiniMax 国内语音识别 asr-1.0。未配置、地址不合法或失败时返回 None。

    余额不足、无资源包或上游繁忙时抛出 AsrQuotaOrBusyError。
    """
    key = minimax_cn_api_key()
    if not key:
        return None
    endpoint = (_env("SHUNSHI_MINIMAX_ASR_URL") or DEFAULT_MINIMAX_ASR_URL).strip()
    if not _host_ok(endpoint, MINIMAX_HOSTS):
        logger.error("[DomesticSpeech] MiniMax ASR endpoint host rejected")
        return None
    model = (_env("SHUNSHI_MINIMAX_ASR_MODEL") or DEFAULT_MINIMAX_ASR_MODEL).strip() or DEFAULT_MINIMAX_ASR_MODEL
    form = aiohttp.FormData()
    safe_name = filename or "audio.wav"
    form.add_field("file", audio_data, filename=safe_name, content_type=_audio_content_type(safe_name))
    form.add_field("model", model)
    form.add_field("response_format", "json")
    payload = None
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(
                endpoint,
                headers={
                    "Authorization": f"Bearer {key}",
                    "language": _minimax_language(language),
                },
                data=form,
                timeout=aiohttp.ClientTimeout(total=timeout),
            ) as response:
                try:
                    payload = await response.json(content_type=None)
                except Exception:  # noqa: BLE001
                    payload = None
                if asr_upstream_quota_or_busy(response.status, payload):
                    logger.error(
                        "[DomesticSpeech] MiniMax ASR quota or busy status=%s code=%s",
                        response.status,
                        _payload_error_code(payload) or "-",
                    )
                    raise AsrQuotaOrBusyError(asr_quota_or_busy_message())
                if response.status != 200:
                    logger.error("[DomesticSpeech] MiniMax ASR status=%s", response.status)
                    return None
    except AsrQuotaOrBusyError:
        raise
    except Exception as exc:  # noqa: BLE001
        logger.error("[DomesticSpeech] MiniMax ASR failed (%s)", type(exc).__name__)
        return None
    if not isinstance(payload, dict):
        return None
    if asr_upstream_quota_or_busy(200, payload):
        logger.error(
            "[DomesticSpeech] MiniMax ASR quota or busy status=200 code=%s",
            _payload_error_code(payload) or "-",
        )
        raise AsrQuotaOrBusyError(asr_quota_or_busy_message())
    base = payload.get("base_resp") if isinstance(payload.get("base_resp"), dict) else {}
    status_code = base.get("status_code")
    if status_code not in (0, None):
        if str(status_code) in _QUOTA_OR_BUSY_CODES:
            raise AsrQuotaOrBusyError(asr_quota_or_busy_message())
        logger.error("[DomesticSpeech] MiniMax ASR business status=%s", status_code)
        return None
    text = payload.get("text")
    if not isinstance(text, str):
        return None
    text = text.strip()
    if not text:
        raise AsrNoSpeechError(NO_SPEECH_MESSAGE)
    return DomesticAsrHit(text=text, model=model, duration_ms=_duration_ms(payload))


async def transcribe_domestic(
    audio_data: bytes,
    filename: str,
    language: Optional[str] = None,
) -> Optional[DomesticAsrHit]:
    """按配置选择国内识别提供商，失败时优雅降级。额度/繁忙在全部候选都失败后抛出。"""
    provider = asr_provider()
    if provider == "siliconflow":
        return None

    order = ["glm", "minimax"] if provider == "glm" else ["minimax", "glm"]
    quota_or_busy = False
    for name in order:
        try:
            if name == "minimax":
                hit = await transcribe_minimax(audio_data, filename, language=language)
                if hit:
                    return hit
            else:
                glm_text = await transcribe_glm(audio_data, filename)
                if glm_text:
                    model = (_env("SHUNSHI_GLM_ASR_MODEL") or DEFAULT_GLM_ASR_MODEL).strip()
                    return DomesticAsrHit(text=glm_text, model=model)
        except AsrNoSpeechError:
            raise
        except AsrQuotaOrBusyError:
            quota_or_busy = True
            continue
    if quota_or_busy:
        raise AsrQuotaOrBusyError(asr_quota_or_busy_message())
    return None


async def synthesize_minimax(text: str, response_format: str = "mp3", speed: float = 1.0, timeout: int = 45) -> Optional[bytes]:
    """调用 MiniMax 中国站 TTS。未配置或失败时返回 None。"""
    key = minimax_cn_api_key()
    if not key:
        return None
    endpoint = (_env("SHUNSHI_MINIMAX_TTS_URL") or DEFAULT_MINIMAX_TTS_URL).strip()
    if not _host_ok(endpoint, MINIMAX_HOSTS):
        logger.error("[DomesticSpeech] MiniMax TTS endpoint host rejected")
        return None
    model = (_env("SHUNSHI_MINIMAX_TTS_MODEL") or DEFAULT_MINIMAX_TTS_MODEL).strip()
    voice = (_env("SHUNSHI_MINIMAX_TTS_VOICE") or DEFAULT_MINIMAX_VOICE).strip()
    fmt = response_format if response_format in {"mp3", "wav", "pcm"} else "mp3"
    payload = {
        "model": model,
        "text": text,
        "stream": False,
        "voice_setting": {"voice_id": voice, "speed": speed, "vol": 1, "pitch": 0},
        "audio_setting": {"sample_rate": 32000, "bitrate": 128000, "format": fmt, "channel": 1},
        "language_boost": "Chinese",
    }
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(
                endpoint,
                headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"},
                json=payload,
                timeout=aiohttp.ClientTimeout(total=timeout),
            ) as response:
                if response.status != 200:
                    logger.error("[DomesticSpeech] MiniMax TTS status=%s", response.status)
                    return None
                body = await response.json(content_type=None)
    except Exception as exc:  # noqa: BLE001
        logger.error("[DomesticSpeech] MiniMax TTS failed (%s)", type(exc).__name__)
        return None
    if not isinstance(body, dict):
        return None
    base = body.get("base_resp") if isinstance(body.get("base_resp"), dict) else {}
    if base.get("status_code") not in (0, None):
        logger.error("[DomesticSpeech] MiniMax TTS business status=%s", base.get("status_code"))
        return None
    audio_hex = ((body.get("data") or {}) if isinstance(body.get("data"), dict) else {}).get("audio")
    if not isinstance(audio_hex, str) or not audio_hex:
        return None
    try:
        audio = bytes.fromhex(audio_hex)
    except ValueError:
        return None
    return audio or None
