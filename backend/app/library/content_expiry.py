"""内容有效期。日期按北京时间。过了有效期就不再当作现行内容。30 天内到期单独列出来。"""
from __future__ import annotations

from datetime import date, datetime, timedelta, timezone

BEIJING = timezone(timedelta(hours=8))
DUE_SOON_DAYS = 30


def beijing_today(now: datetime | None = None) -> date:
    current = now or datetime.now(BEIJING)
    if current.tzinfo is None:
        current = current.replace(tzinfo=BEIJING)
    return current.astimezone(BEIJING).date()


def classify_expiry(valid_until: str, today: date) -> str:
    raw = (valid_until or "").strip()
    if not raw:
        return "未记录"
    try:
        until = date.fromisoformat(raw[:10])
    except ValueError:
        return "未记录"
    if until < today:
        return "已失效"
    if until <= today + timedelta(days=DUE_SOON_DAYS):
        return "即将到期"
    return "有效"


def visible_items(items: list[dict], today: date, date_key: str = "valid_until") -> list[dict]:
    """已失效的不进入现行列表。其余带上到期状态。"""
    kept = []
    for item in items:
        state = classify_expiry(str(item.get(date_key) or ""), today)
        if state == "已失效":
            continue
        kept.append({**item, "expiry_state": state})
    return kept


def weekly_expiry_report(items: list[dict], today: date, date_key: str = "valid_until") -> dict:
    expired = []
    due_soon = []
    for item in items:
        state = classify_expiry(str(item.get(date_key) or ""), today)
        if state == "已失效":
            expired.append({**item, "expiry_state": state})
        elif state == "即将到期":
            due_soon.append({**item, "expiry_state": state})
    return {
        "today": today.isoformat(),
        "expired": expired,
        "due_within_30_days": due_soon,
    }
