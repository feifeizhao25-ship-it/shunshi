"""暖时禾国内版 — 原创中文冥想音频库。

- 目录来自 ``app/data/meditation_cn/tracks.json``（原创脚本 + 音频元数据），音频文件在
  ``app/static/audio/meditation/``，由 ``/static`` 对外提供；也可以用环境变量
  ``SHUNSHI_MEDITATION_AUDIO_BASE_URL`` 指向对象存储 / CDN，客户端包里不内置音频。
- 人声是 AI 合成语音，响应里带显式标识 ``ai_label``，并带 ``X-AI-Generated`` 响应头。
- 只返回磁盘上真有音频文件的条目；一个都没有时返回空列表，由客户端显示空状态，不编造条目。
- 内容仅用于放松与作息参考，不是医疗服务，不含诊断、疗效或用药表述。
"""

from __future__ import annotations

import json
import os
import re
from datetime import date
from functools import lru_cache
from pathlib import Path
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from ..locale_context import RequestLocale, request_locale

from ..aigc import AI_HEADERS
from ..product_access import _is_admin
from ..safety.config import CRISIS_HOTLINE
from ..services.content_review import is_publicly_visible
from ..services.home_recommend import season_on
from ..utils import solar_term_calendar

router = APIRouter(prefix="/api/v1/meditation", tags=["meditation-cn"])

_APP_DIR = Path(__file__).resolve().parents[1]
CATALOG_PATH = _APP_DIR / "data" / "meditation_cn" / "tracks.json"
AUDIO_DIR = _APP_DIR / "static" / "audio" / "meditation"
AUDIO_URL_PREFIX = "/static/audio/meditation/"

AI_AUDIO_LABEL = "AI 合成语音"
DISCLAIMER = (
    "本音频由 AI 合成语音朗读，仅用于放松与作息参考，不是医疗服务，也不能替代专业诊疗。"
    f"练习中感到不适请立即停止；如长期睡不好或情绪持续低落，请咨询医生或拨打 {CRISIS_HOTLINE} 心理援助热线。"
)

CATEGORY_ORDER = ["breathing", "sleep", "solar_term", "quick"]
_PAUSE = re.compile(r"<#[\d.]+#>")


@lru_cache(maxsize=1)
def _catalog() -> dict:
    return json.loads(CATALOG_PATH.read_text(encoding="utf-8"))


def reload_catalog() -> None:
    """测试或热更新目录后调用。"""
    _catalog.cache_clear()


def _audio_url(track_id: str) -> str:
    base = os.environ.get("SHUNSHI_MEDITATION_AUDIO_BASE_URL", "").strip().rstrip("/")
    return f"{base}/{track_id}.mp3" if base else f"{AUDIO_URL_PREFIX}{track_id}.mp3"


def _current_season(day: date | None = None) -> str:
    """国内季节跟节气表走（立冬起算冬），和首页、今日推荐用同一张表；不按公历月份桶
    （按月份算，11 月 7 日立冬以后还会把「霜降：收敛」标成当季推荐）。"""
    return season_on(day or solar_term_calendar.beijing_today())


def _available(track: dict) -> bool:
    return (AUDIO_DIR / f"{track['id']}.mp3").is_file()


def _review_status_of(track: dict) -> str:
    return str(track.get("review_status") or _catalog().get("review_status") or "待审核")


def _visible_to_public(track: dict) -> bool:
    return _available(track) and is_publicly_visible(_review_status_of(track))


def _include_pending(request: Request | None) -> bool:
    return bool(request is not None and _is_admin(request))


def _public(track: dict, *, detail: bool = False, season: str | None = None) -> dict:
    item = {
        "id": track["id"],
        "title": track["title"],
        "subtitle": track["subtitle"],
        "category": track["category"],
        "category_label": track["category_label"],
        "duration_seconds": track.get("duration_seconds"),
        "size_bytes": track.get("size_bytes"),
        "best_time": track["best_time"],
        "season": track.get("season"),
        "term": track.get("term"),
        "tags": track.get("tags", []),
        "is_premium": bool(track.get("is_premium", False)),
        "audio_url": _audio_url(track["id"]),
        "ai_generated": True,
        "ai_label": AI_AUDIO_LABEL,
        "review_status": _review_status_of(track),
        "recommended": bool(season and track.get("season") == season),
    }
    if detail:
        item["transcript"] = _PAUSE.sub("", "".join(track["text"]))
        item["disclaimer"] = DISCLAIMER
    return item


@router.get("/library")
async def meditation_library(
    request: Request,
    response: Response,
    loc: RequestLocale = Depends(request_locale),
    category: Optional[str] = Query(None, description="breathing / sleep / solar_term / quick"),
    season: Optional[str] = Query(None, description="spring / summer / autumn / winter；不传则按当前季节排序"),
    best_time: Optional[str] = Query(None, description="morning / afternoon / evening / night / any"),
):
    response.headers.update(AI_HEADERS)
    if loc.is_global:
        # 冥想音频的文稿 / 标题只有中文版；国际版不返回中文，给英文的暂不提供状态。
        return {"data": {"items": [], "total": 0, "season": season or _current_season(), "categories": [],
                         "available": False,
                         "message": "Guided meditation audio is not available in English yet.",
                         "disclaimer": "General wellness content, not medical advice."}}
    pending_ok = _include_pending(request)
    tracks = [t for t in _catalog()["tracks"] if (_available(t) if pending_ok else _visible_to_public(t))]
    if category:
        tracks = [t for t in tracks if t["category"] == category]
    if best_time:
        tracks = [t for t in tracks if t["best_time"] in (best_time, "any")]
    current = season or _current_season()
    if season:
        tracks = [t for t in tracks if t.get("season") in (None, season)]
    # 当前季节的节气冥想排前面，其余按分类顺序
    tracks.sort(key=lambda t: (t.get("season") != current,
                               CATEGORY_ORDER.index(t["category"]) if t["category"] in CATEGORY_ORDER else 99))
    items = [_public(t, season=current) for t in tracks]
    labels = {t["category"]: t["category_label"] for t in _catalog()["tracks"]}
    return {
        "data": {
            "items": items,
            "total": len(items),
            "season": current,
            "categories": [{"id": c, "label": labels.get(c, c)} for c in CATEGORY_ORDER],
            "ai_label": AI_AUDIO_LABEL,
            "disclaimer": DISCLAIMER,
            "review_status": _catalog().get("review_status", "待审核") if pending_ok else "已审核",
        }
    }


@router.get("/library/{track_id}")
async def meditation_track(track_id: str, request: Request, response: Response, loc: RequestLocale = Depends(request_locale)):
    response.headers.update(AI_HEADERS)
    if loc.is_global:
        raise HTTPException(status_code=404, detail="This meditation is not available in English yet.")
    pending_ok = _include_pending(request)
    for track in _catalog()["tracks"]:
        if track["id"] != track_id or not _available(track):
            continue
        if not pending_ok and not _visible_to_public(track):
            break
        return {"data": _public(track, detail=True, season=_current_season())}
    raise HTTPException(status_code=404, detail="没有找到这条冥想音频")
