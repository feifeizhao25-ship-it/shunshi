"""
暖时禾 AI 语音 API 路由
/api/v1/speech/*

端点:
  POST /api/v1/speech/tts         - 文字转语音
  POST /api/v1/speech/asr         - 语音识别
  GET  /api/v1/speech/models      - 获取可用模型列表
  GET  /api/v1/speech/voices      - 获取可用音色列表
  POST /api/v1/speech/chat-voice  - AI 对话 + 语音回复 (组合端点)

作者: Claw 🦅
日期: 2026-03-19
"""

import logging
import re
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Request, UploadFile, File, Form
from fastapi.responses import Response, JSONResponse
from pydantic import BaseModel, Field

from sqlalchemy.orm import Session

from app.config import Settings
from app.deps import current_user, get_session, get_settings
from app.error_catalog import text as catalog_text
from app.locale_context import RequestLocale, request_locale
from app.services.domestic_speech import asr_quota_or_busy_message, asr_unconfigured_message
from app.services.speech_quota import assert_audio_limits, max_tts_chars, reserve
from app.services.speech_service import (
    get_speech_service,
    TTSError,
    ASRError,
)

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/v1/speech", tags=["speech"])

_MESSAGES = {
    "empty_audio": ("音频文件为空", "The audio file is empty."),
    "no_speech": ("未能识别出语音内容", "No speech was detected. Please try again."),
    "asr_failed": ("没有听清，请再说一遍", "Sorry, I didn't catch that. Please say it again."),
    "tts_failed": ("语音播报暂时不可用，请稍后再试", "Voice playback is unavailable right now. Please try again later."),
    "voice_failed": ("语音对话暂时不可用，请稍后再试", "Voice chat is unavailable right now. Please try again later."),
    "too_long_text": ("这段文字太长，请缩短后再朗读", "That text is too long to read aloud. Please shorten it."),
}


def _speakable(text: str) -> str:
    """朗读前去掉 Markdown 记号，只留下能读出声的文字。"""
    cleaned = text or ""
    cleaned = re.sub(r"```[\s\S]*?```", " ", cleaned)
    cleaned = re.sub(r"!\[([^\]]*)\]\([^)]*\)", r"\1", cleaned)
    cleaned = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", cleaned)
    cleaned = re.sub(r"^#{1,6}\s*", "", cleaned, flags=re.M)
    cleaned = re.sub(r"^>\s?", "", cleaned, flags=re.M)
    cleaned = re.sub(r"^\s*[-*+]\s+", "", cleaned, flags=re.M)
    cleaned = re.sub(r"[*_`#~]+", "", cleaned)
    return re.sub(r"\s+", " ", cleaned).strip()


def _speech_user(request: Request, user_id: str = Depends(current_user)) -> str:
    return getattr(request.state, "user_id", None) or user_id


def _msg(locale: RequestLocale, key: str) -> str:
    zh, en = _MESSAGES[key]
    return en if locale.is_global else zh


def _asr_language(locale: RequestLocale) -> Optional[str]:
    """International users speak English; domestic keeps auto-detect (Chinese)."""
    return "en" if locale.is_global else None

# 文字对话响应里与合规有关的字段，语音对话原样带上（AI 标识、年龄提示、连续使用提醒、安全标记）。
_CHAT_PASSTHROUGH_FIELDS = frozenset({
    "ai_generated", "ai_label", "ai_notice", "safety_flag", "care_status",
    "usage_reminder", "age_declared", "minor_mode", "minor_notice", "senior_notice",
})


# ==================== 请求/响应模型 ====================

class TTSRequest(BaseModel):
    """TTS 请求"""
    text: str = Field(..., min_length=1, max_length=5000, description="要转换的文本")
    model: str = Field(default="fish-speech-1.5", description="TTS 模型：本接口默认 fish-speech-1.5；可选 cosyvoice2、fish-speech-1.5、fish-speech-1.4（各模型音色见 GET /voices）")
    voice: str = Field(default="benjamin", description="音色，须是所选模型支持的（见 GET /voices）")
    response_format: str = Field(default="mp3", description="输出格式 (mp3, wav, pcm, opus)")
    speed: float = Field(default=1.0, ge=0.5, le=2.0, description="语速 (0.5-2.0)")


class ASRResponse(BaseModel):
    """ASR 响应"""
    text: str
    model: str
    language: str = ""
    confidence: float = 0.0
    duration_ms: int = 0
    latency_ms: int = 0


class ModelsResponse(BaseModel):
    """模型列表响应"""
    tts_models: list
    asr_models: list


class VoicesResponse(BaseModel):
    """音色列表响应"""
    voices: list


# ==================== 端点 ====================

@router.post("/tts", summary="文字转语音")
async def text_to_speech(
    request: TTSRequest,
    locale: RequestLocale = Depends(request_locale),
    user_id: str = Depends(_speech_user),
    settings: Settings = Depends(get_settings),
):
    """
    将文字转换为语音
    
    支持的模型和音色（以 GET /api/v1/speech/voices 的返回为准）:
    - cosyvoice2: alex, benjamin, diana, anna, eric, shuangkuai（双快，童声·活泼）
    - fish-speech-1.5（本接口默认）: benjamin (男声), diana (女声), alex (中性)
    - fish-speech-1.4: benjamin (男声)
    
    返回音频文件 (mp3/wav 格式)
    """
    lang = "en" if locale.is_global else "zh"
    spoken = _speakable(request.text)
    if not spoken:
        raise HTTPException(status_code=400, detail="没有可以朗读的文字" if lang == "zh" else "There is nothing to read aloud.")
    if len(spoken) > max_tts_chars():
        raise HTTPException(status_code=400, detail=_msg(locale, "too_long_text"))
    if not locale.is_global:
        if settings.redis_url:
            await reserve(settings.redis_url, user_id, "tts")
        elif settings.env == "production":
            raise HTTPException(status_code=503, detail=catalog_text("speech_quota_unavailable", lang))
    try:
        service = get_speech_service()
        result = await service.text_to_speech(
            text=spoken,
            model=request.model,
            voice=request.voice,
            response_format=request.response_format,
            speed=request.speed,
        )
        
        # 返回音频流
        content_type_map = {
            "mp3": "audio/mpeg",
            "wav": "audio/wav",
            "pcm": "audio/pcm",
            "opus": "audio/opus",
        }
        content_type = content_type_map.get(request.response_format, "audio/mpeg")
        
        return Response(
            content=result.audio_data,
            media_type=content_type,
            headers={
                "X-Speech-Model": result.model,
                "X-Speech-Voice": result.voice,
                "X-Speech-Latency-Ms": str(result.latency_ms),
                "X-Speech-Format": result.format,
            },
        )
        
    except TTSError as e:
        raw = str(e)
        # 没配好朗读服务时，不把密钥名返回去，也不写成「请求内容有误」。
        if "未配置" in raw or "尚未" in raw or "API_KEY" in raw or "not configured" in raw.lower():
            raise HTTPException(status_code=503, detail=catalog_text("speech_unconfigured", lang))
        raise HTTPException(status_code=503, detail=catalog_text("service_unavailable", lang))
    except HTTPException:
        raise
    except Exception as e:
        logger.error("[Speech API] TTS 错误: %s", type(e).__name__)
        raise HTTPException(status_code=503, detail=catalog_text("service_unavailable", lang))


@router.post("/asr", summary="语音识别")
async def speech_to_text(
    file: UploadFile = File(..., description="音频文件 (wav, mp3, m4a, flac, ogg)"),
    model: str = Form(default="sensevoice", description="ASR 模型 (sensevoice, telespeech)"),
    language: Optional[str] = Form(default=None, description="指定语言 (zh, en, ja, ko, yue)"),
    locale: RequestLocale = Depends(request_locale),
    user_id: str = Depends(_speech_user),
    settings: Settings = Depends(get_settings),
):
    """
    语音识别 (ASR)
    
    支持的模型:
    - asr-1.0: 国内默认（配置 MINIMAX_CN_API_KEY 后启用，可用 SHUNSHI_ASR_PROVIDER 切换）
    - glm-asr-2512: 国内备选（配置 GLM_API_KEY 后作为降级）
    - sensevoice: 多语言识别 (中/英/日/韩/粤)
    - telespeech: 中文识别
    
    支持的音频格式: wav, mp3, m4a, flac, ogg
    单次最长约 30 秒，文件不超过 8MB。须登录。
    """
    lang = "en" if locale.is_global else "zh"
    try:
        audio_data = await file.read()
        if not audio_data:
            raise HTTPException(status_code=400, detail=_msg(locale, "empty_audio"))
        if not locale.is_global:
            assert_audio_limits(audio_data, file.filename or "audio.wav")
            if settings.redis_url:
                await reserve(settings.redis_url, user_id, "asr")
            elif settings.env == "production":
                raise HTTPException(status_code=503, detail=catalog_text("speech_quota_unavailable", lang))

        service = get_speech_service()
        result = await service.speech_to_text(
            audio_data=audio_data,
            model=model,
            filename=file.filename or "audio.wav",
            language=language or _asr_language(locale),
        )

        return ASRResponse(
            text=result.text,
            model=result.model,
            latency_ms=result.latency_ms,
        )

    except ASRError as e:
        raw = str(e)
        if "额度不足" in raw or "服务繁忙" in raw:
            raise HTTPException(
                status_code=429,
                detail=asr_quota_or_busy_message() if lang == "zh" else catalog_text("speech_asr_quota_or_busy", lang),
            )
        if "尚未" in raw or "未配置" in raw or "API_KEY" in raw:
            raise HTTPException(status_code=503, detail=asr_unconfigured_message() if lang == "zh" else catalog_text("speech_asr_unconfigured", lang))
        if "未检测到有效语音" in raw:
            raise HTTPException(status_code=400, detail=raw if lang == "zh" else _msg(locale, "no_speech"))
        raise HTTPException(status_code=400, detail=_msg(locale, "asr_failed"))
    except HTTPException:
        raise
    except Exception as e:
        logger.error("[Speech API] ASR 错误: %s", type(e).__name__)
        raise HTTPException(status_code=500, detail=_msg(locale, "asr_failed"))


@router.get("/models", summary="获取可用语音模型")
async def get_models():
    """获取所有可用的 TTS 和 ASR 模型"""
    service = get_speech_service()
    return ModelsResponse(
        tts_models=service.get_available_tts_models(),
        asr_models=service.get_available_asr_models(),
    )


@router.get("/voices", summary="获取可用音色")
async def get_voices():
    """获取所有可用的 TTS 音色"""
    service = get_speech_service()
    voices = service.get_available_voices()
    return VoicesResponse(
        voices=[
            {
                "id": v.id,
                "label": v.label,
                "model": v.model_key,
            }
            for v in voices
        ]
    )


@router.post("/chat-voice", summary="AI 对话 + 语音回复")
async def chat_voice(
    file: UploadFile = File(..., description="语音消息"),
    model: str = Form(default="sensevoice", description="ASR 模型"),
    tts_model: str = Form(default="fish-speech-1.5", description="TTS 模型"),
    voice: str = Form(default="benjamin", description="回复音色"),
    locale: RequestLocale = Depends(request_locale),
    user_id: str = Depends(current_user),
    session: Session = Depends(get_session),
    settings: Settings = Depends(get_settings),
):
    """
    语音对话: 语音输入 → 文字识别 → AI 回复 → 语音输出
    
    流程:
    1. 将用户语音转为文字 (ASR)
    2. 调用 AI 聊天生成回复文字
    3. 将回复文字转为语音 (TTS)
    4. 返回语音 + 文字
    """
    try:
        # Step 1: ASR
        audio_data = await file.read()
        if not locale.is_global:
            assert_audio_limits(audio_data, file.filename or "audio.wav")
            if settings.redis_url:
                await reserve(settings.redis_url, user_id, "asr")
            elif settings.env == "production":
                raise HTTPException(status_code=503, detail=catalog_text("speech_quota_unavailable", "zh"))
        service = get_speech_service()
        
        asr_result = await service.speech_to_text(
            audio_data=audio_data,
            model=model,
            filename=file.filename or "audio.wav",
            language=_asr_language(locale),
        )
        
        if not asr_result.text:
            raise HTTPException(status_code=400, detail=_msg(locale, "no_speech"))
        
        # Step 2: AI 对话 —— 与文字对话走同一条链路（安全守卫、年龄保护、额度、境内模型、
        # 输出拦截、AI 标识、连续使用提醒、对话记录），不在这里另写一套。
        from app.routers.chat import ChatBody, chat as domestic_chat

        result = await domestic_chat(
            body=ChatBody(message=asr_result.text), user_id=user_id,
            session=session, settings=settings, locale=locale,
        )
        reply_text = result["content"]

        # Step 3: TTS
        if not locale.is_global:
            if settings.redis_url:
                await reserve(settings.redis_url, user_id, "tts")
            elif settings.env == "production":
                raise HTTPException(status_code=503, detail=catalog_text("speech_quota_unavailable", "zh"))
        tts_result = await service.text_to_speech(
            text=_speakable(reply_text)[: max_tts_chars()],
            model=tts_model,
            voice=voice,
        )
        
        return JSONResponse(
            content={
                "asr_text": asr_result.text,
                "reply_text": reply_text,
                **{k: v for k, v in result.items() if k in _CHAT_PASSTHROUGH_FIELDS},
                "audio_format": tts_result.format,
                "audio_base64": tts_result.audio_data.hex(),
                "asr_latency_ms": asr_result.latency_ms,
                "tts_latency_ms": tts_result.latency_ms,
                "total_latency_ms": asr_result.latency_ms + tts_result.latency_ms,
            },
            headers={
                "X-ASR-Latency-Ms": str(asr_result.latency_ms),
                "X-TTS-Latency-Ms": str(tts_result.latency_ms),
            },
        )
        
    except HTTPException:
        raise
    except ASRError as e:
        raw = str(e)
        logger.warning("[Speech API] chat-voice 识别失败: %s", type(e).__name__)
        lang = "en" if locale.is_global else "zh"
        if "额度不足" in raw or "服务繁忙" in raw:
            raise HTTPException(
                status_code=429,
                detail=asr_quota_or_busy_message() if lang == "zh" else catalog_text("speech_asr_quota_or_busy", lang),
            )
        if "尚未" in raw or "未配置" in raw or "API_KEY" in raw:
            raise HTTPException(status_code=503, detail=asr_unconfigured_message() if lang == "zh" else catalog_text("speech_asr_unconfigured", lang))
        raise HTTPException(status_code=400, detail=_msg(locale, "asr_failed"))
    except TTSError as e:
        logger.warning("[Speech API] chat-voice 合成失败: %s", e)
        raise HTTPException(status_code=400, detail=_msg(locale, "tts_failed"))
    except Exception as e:
        # 原始异常只进日志，不放进响应（里面可能有接口地址、状态码、密钥片段）。
        logger.error("[Speech API] chat-voice 错误: %s", e)
        raise HTTPException(status_code=500, detail=_msg(locale, "voice_failed"))
