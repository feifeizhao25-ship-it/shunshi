"""应用内提醒。推送通道默认空着，不外发。"""
from __future__ import annotations

from datetime import datetime

SLOTS = ("morning", "noon", "evening")
_LABELS = {
    "morning": ("早间提醒", "Morning reminder"),
    "noon": ("午间提醒", "Midday reminder"),
    "evening": ("晚间提醒", "Evening reminder"),
}


def in_quiet_hours(quiet: dict | None, now: datetime) -> bool:
    quiet = quiet or {}
    if not quiet.get("enabled"):
        return False
    start = quiet.get("start_time")
    end = quiet.get("end_time")
    if not start or not end:
        return False
    current = now.strftime("%H:%M")
    if start < end:
        return start <= current < end
    return current >= start or current < end


def in_app_reminders(
    *,
    lang: str,
    quiet: dict | None = None,
    preferences: dict | None = None,
    now: datetime | None = None,
    push_provider: str = "",
) -> dict:
    """列出应用内提醒。push_provider 留空时 pushed 一定是 false，这里不调用任何推送服务。"""
    moment = now or datetime.now()
    english = lang == "en"
    preferences = preferences or {}
    items = []
    if not in_quiet_hours(quiet, moment):
        for slot in SLOTS:
            if preferences.get(slot) is False:
                continue
            zh, en = _LABELS[slot]
            items.append({
                "slot": slot,
                "title": en if english else zh,
                "channel": "in_app",
                "review_status": "Pending review" if english else "待审核",
            })
    return {
        "items": items,
        "pushed": False,
        "push_provider": (push_provider or "").strip(),
    }
