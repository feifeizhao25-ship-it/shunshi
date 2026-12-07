"""卡片「报告错误」。只记下截止时间，不把未处理的举报标成已处理。"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone


def open_report(card_id: str, reported_at: datetime, open_reports: dict[str, datetime]) -> dict:
    card = (card_id or "").strip()
    if not card:
        raise ValueError("缺少卡片")
    moment = reported_at if reported_at.tzinfo else reported_at.replace(tzinfo=timezone.utc)
    if card in open_reports:
        due = open_reports[card]
        return {"card_id": card, "status": "待处理", "due_at": due, "opened": False}
    due = moment + timedelta(hours=24)
    open_reports[card] = due
    return {"card_id": card, "status": "待处理", "due_at": due, "opened": True}


def overdue(open_reports: dict[str, datetime], now: datetime) -> list[str]:
    moment = now if now.tzinfo else now.replace(tzinfo=timezone.utc)
    return sorted(card for card, due in open_reports.items() if due <= moment)
