"""技能能不能对外。没有来源、方法或版本就不放行。审核人留空时不写入。

穴位在国内只作为文化参考。国际市场不放出穴位。
"""
from __future__ import annotations

from datetime import date

ACUPOINT_CULTURE_NOTE = "文化参考，不是诊疗"
_INTL_MARKETS = {"intl", "en", "global"}


def _filled(value) -> bool:
    if isinstance(value, list):
        return any(str(item).strip() for item in value)
    return bool(str(value or "").strip())


def can_release(meta: dict, today: date | None = None) -> bool:
    if not _filled(meta.get("sources")):
        return False
    if not _filled(meta.get("method")):
        return False
    if not _filled(meta.get("version")):
        return False
    raw = str(meta.get("valid_until") or "").strip()
    if not raw:
        return True
    try:
        until = date.fromisoformat(raw)
    except ValueError:
        return False
    return until >= (today or date.today())


def release_record(meta: dict) -> dict:
    record = {
        "method": str(meta.get("method") or "").strip(),
        "sources": list(meta.get("sources") or []),
        "version": str(meta.get("version") or "").strip(),
        "valid_until": str(meta.get("valid_until") or "").strip(),
    }
    reviewer = str(meta.get("reviewer") or "").strip()
    if reviewer:
        record["reviewer"] = reviewer
    return record


def _is_acupoint(meta: dict) -> bool:
    category = str(meta.get("category") or "").strip().lower()
    tags = [str(item).strip().lower() for item in (meta.get("tags") or [])]
    return category == "acupoint" or "acupoint" in tags


def _intl(market: str) -> bool:
    return market.strip().lower() in _INTL_MARKETS


def visible_for_market(meta: dict, market: str = "cn", today: date | None = None) -> bool:
    if not can_release(meta, today=today):
        return False
    if _is_acupoint(meta) and _intl(market):
        return False
    return True


def public_record(meta: dict, market: str = "cn") -> dict:
    record = release_record(meta)
    if _is_acupoint(meta) and not _intl(market):
        record["culture_note"] = ACUPOINT_CULTURE_NOTE
    return record
