"""国内语音接口的每日次数与单次时长/大小限制。

云端识别、朗读都要登录后才能用。次数按北京时间自然日累计；Redis 不可用时拒绝调用，
不把故障当成「今天还没用过」。日志和异常里不出现密钥。
"""
from __future__ import annotations

import hashlib
import logging
import os
import struct
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

import redis.asyncio as redis
from fastapi import HTTPException

logger = logging.getLogger(__name__)
SH = ZoneInfo("Asia/Shanghai")

# 单次上限：识别音频、朗读文本。可用环境变量收紧，不能放宽到超过硬顶。
HARD_MAX_AUDIO_BYTES = 8 * 1024 * 1024
HARD_MAX_AUDIO_SECONDS = 30
HARD_MAX_TTS_CHARS = 800
DEFAULT_ASR_DAILY = 40
DEFAULT_TTS_DAILY = 80

RESERVE = """
local used = tonumber(redis.call('GET', KEYS[1]) or '0')
local limit = tonumber(ARGV[1])
if limit >= 0 and used >= limit then return 0 end
redis.call('INCR', KEYS[1])
redis.call('EXPIREAT', KEYS[1], ARGV[2])
return 1
"""


def _int_env(name: str, default: int, hard_max: int | None = None) -> int:
    raw = (os.getenv(name) or "").strip()
    try:
        value = int(raw) if raw else default
    except ValueError:
        value = default
    if value < 1:
        value = default
    if hard_max is not None:
        value = min(value, hard_max)
    return value


def max_audio_bytes() -> int:
    return _int_env("SHUNSHI_SPEECH_MAX_AUDIO_BYTES", HARD_MAX_AUDIO_BYTES, HARD_MAX_AUDIO_BYTES)


def max_audio_seconds() -> int:
    return _int_env("SHUNSHI_SPEECH_MAX_AUDIO_SECONDS", HARD_MAX_AUDIO_SECONDS, HARD_MAX_AUDIO_SECONDS)


def max_tts_chars() -> int:
    return _int_env("SHUNSHI_SPEECH_MAX_TTS_CHARS", HARD_MAX_TTS_CHARS, HARD_MAX_TTS_CHARS)


def daily_limit(kind: str) -> int:
    if kind == "asr":
        return _int_env("SHUNSHI_SPEECH_ASR_DAILY", DEFAULT_ASR_DAILY)
    return _int_env("SHUNSHI_SPEECH_TTS_DAILY", DEFAULT_TTS_DAILY)


def wav_duration_seconds(data: bytes) -> float | None:
    """从 WAV 头读时长。不是 WAV 或头不完整时返回 None。"""
    if len(data) < 44 or data[0:4] != b"RIFF" or data[8:12] != b"WAVE":
        return None
    offset = 12
    byte_rate = None
    data_size = None
    while offset + 8 <= len(data):
        chunk_id = data[offset : offset + 4]
        chunk_size = struct.unpack_from("<I", data, offset + 4)[0]
        start = offset + 8
        if chunk_id == b"fmt " and chunk_size >= 16 and start + 16 <= len(data):
            byte_rate = struct.unpack_from("<I", data, start + 8)[0]
        elif chunk_id == b"data":
            data_size = chunk_size
            break
        offset = start + chunk_size + (chunk_size & 1)
    if not byte_rate or data_size is None:
        return None
    return data_size / float(byte_rate)


def estimate_duration_seconds(data: bytes, filename: str) -> float | None:
    wav = wav_duration_seconds(data)
    if wav is not None:
        return wav
    # 非 WAV：按 16 kHz / 16 bit / 单声道的保守上限估，避免超长录音绕过时长限制。
    name = (filename or "").lower()
    if name.endswith((".m4a", ".aac", ".mp3", ".webm", ".ogg")):
        return len(data) / 4000.0
    return None


def assert_audio_limits(data: bytes, filename: str) -> None:
    if not data:
        raise HTTPException(status_code=400, detail="音频文件为空")
    if len(data) > max_audio_bytes():
        raise HTTPException(status_code=413, detail="这段录音太大，请缩短后再试，最长不超过半分钟。")
    seconds = estimate_duration_seconds(data, filename)
    if seconds is not None and seconds > max_audio_seconds() + 0.5:
        raise HTTPException(status_code=400, detail="这段录音超过半分钟，请分成较短的几段再说。")


def _keys(user_id: str, kind: str, now: datetime | None = None) -> tuple[str, int]:
    now = (now or datetime.now(SH)).astimezone(SH)
    expires = int(datetime.combine(now.date() + timedelta(days=1), datetime.min.time(), tzinfo=SH).timestamp())
    identity = hashlib.sha256(user_id.encode()).hexdigest()
    return f"shunshi:speech:{kind}:{{{now.date()}:{identity}}}", expires


async def reserve(redis_url: str, user_id: str, kind: str) -> None:
    """占用一次当日额度。没有 Redis、连不上或次数用完都拒绝。"""
    if not (redis_url or "").strip():
        raise HTTPException(status_code=503, detail="语音额度服务暂不可用，请稍后重试")
    key, expires = _keys(user_id, kind)
    try:
        async with redis.from_url(redis_url, socket_timeout=3, socket_connect_timeout=3) as client:
            ok = int(await client.eval(RESERVE, 1, key, daily_limit(kind), expires))
    except HTTPException:
        raise
    except Exception as exc:  # noqa: BLE001
        logger.error("Speech quota unavailable (%s)", type(exc).__name__)
        raise HTTPException(status_code=503, detail="语音额度服务暂不可用，请稍后重试") from None
    if not ok:
        label = "语音识别" if kind == "asr" else "语音播报"
        raise HTTPException(status_code=429, detail=f"今日{label}次数已达上限，将于北京时间零点重置")
