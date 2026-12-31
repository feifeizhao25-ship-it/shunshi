"""桌面小组件快照：只读取现有节气计划与打卡记录，不改回看模型。

未登录或没有记录时返回真实引导文案，不编造连续天数或今日事项。
"""
from __future__ import annotations

from datetime import date, timedelta
from typing import Any

from app.services.seasons_plans import DISCLAIMER, POSITIONING

EMPTY_TODAY = "打开暖时禾，看看今天的一件小事。"
EMPTY_STREAK = "还没有连续记录。打开暖时禾，记下今天的一件小事。"
DEEP_LINK = "/solar"


def consecutive_streak(checkin_dates: list[str], today: date) -> int:
    days = set()
    for raw in checkin_dates:
        try:
            days.add(date.fromisoformat(str(raw)))
        except ValueError:
            continue
    if not days:
        return 0
    cursor = today if today in days else today - timedelta(days=1)
    if cursor not in days:
        return 0
    streak = 0
    while cursor in days:
        streak += 1
        cursor -= timedelta(days=1)
    return streak


def today_one_thing(plan: dict[str, Any] | None, *, signed_in: bool, today_checked: bool) -> str:
    if not signed_in or not plan:
        return EMPTY_TODAY
    days = plan.get("days") or []
    today = days[0] if days else {}
    focus = str(today.get("focus") or "").strip()
    prompt = str(today.get("checkin_prompt") or "").strip()
    action = focus or prompt
    if not action:
        return EMPTY_TODAY
    if today_checked:
        return f"今天已记下：{action}"
    return action


def build_today_widget_snapshot(
    *,
    day: date,
    plan: dict[str, Any] | None,
    checkins: list[dict[str, Any]],
    signed_in: bool,
) -> dict[str, Any]:
    window = (plan or {}).get("window") or {}
    term = str((plan or {}).get("term") or window.get("name") or "")
    next_name = str(window.get("next_name") or "")
    days_remaining = window.get("days_remaining")
    try:
        days_to_next = int(days_remaining) + 1 if days_remaining is not None else 0
    except (TypeError, ValueError):
        days_to_next = 0
    dates = [str(row.get("checkin_date")) for row in checkins if row.get("checkin_date")]
    today_iso = day.isoformat()
    today_checked = today_iso in dates
    streak = consecutive_streak(dates, day) if signed_in else 0
    one_thing = today_one_thing(plan, signed_in=signed_in, today_checked=today_checked)
    if not signed_in:
        streak_label = "登录后显示你自己的连续记录"
        empty = True
        empty_hint = "登录并打开暖时禾后，小组件会显示你自己的节气陪伴，不会展示示例记录。"
    elif streak <= 0:
        streak_label = EMPTY_STREAK
        empty = True
        empty_hint = EMPTY_STREAK
    else:
        streak_label = f"已连续记下 {streak} 天"
        empty = False
        empty_hint = ""
    return {
        "solar_term": term,
        "next_term": next_name,
        "days_to_next": days_to_next,
        "today_one_thing": one_thing,
        "today_checked": today_checked if signed_in else False,
        "streak_days": streak,
        "streak_label": streak_label,
        "empty": empty,
        "empty_hint": empty_hint,
        "deep_link": DEEP_LINK,
        "date": today_iso,
        "positioning": POSITIONING,
        "disclaimer": DISCLAIMER,
        "signed_in": signed_in,
    }
