"""技能能不能对外。没有来源、方法或版本就不放行。审核人留空时不写入。"""
from __future__ import annotations

from datetime import date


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
