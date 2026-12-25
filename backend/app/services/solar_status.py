"""读取用户自己记下的睡眠、心情、精力，供节气回看和体质时间线使用。

只汇总真实记录。样本不够时返回空态说明，不补写示例数字，也不画假曲线。
描述只谈用户自己的分数变化，不写疗效或诊断。
"""
from __future__ import annotations

from datetime import date, timedelta
from typing import Any

SCORE_LABELS = {
    "mood": "心情",
    "sleep_quality": "睡眠",
    "energy": "精力",
    "sleep_hours": "睡眠时长",
}
EMPTY_STATUS = (
    "这一段时间还没有睡眠、心情或精力记录。"
    "去每日打卡或写一篇日记后，回看时才能对照你自己的状态。"
    "没有记录时不会补写示例分数，也不会画出示例曲线。"
)


def _as_day(value: Any) -> str | None:
    if value is None:
        return None
    text = str(value)[:10]
    try:
        date.fromisoformat(text)
    except ValueError:
        return None
    return text


def _as_score(value: Any) -> float | None:
    if value is None or value == "":
        return None
    try:
        number = float(value)
    except (TypeError, ValueError):
        return None
    if number <= 0:
        return None
    return number


def load_status_records(user_id: str, start: str, end: str) -> list[dict[str, Any]]:
    """合并日记、每日打卡和关怀记录。同一天多项时保留当天最后读到的有效分数。"""
    by_day: dict[str, dict[str, Any]] = {}

    def _touch(day: str) -> dict[str, Any]:
        row = by_day.setdefault(day, {"date": day, "sources": []})
        return row

    try:
        from app.db.database import session_factory
        from app.models.journal import JournalEntry
        from app.models.diary import DiaryEntry

        session = session_factory()
        try:
            journals = (
                session.query(JournalEntry)
                .filter(JournalEntry.user_id == user_id, JournalEntry.date >= start, JournalEntry.date <= end)
                .all()
            )
            for item in journals:
                day = _as_day(item.date)
                if not day:
                    continue
                row = _touch(day)
                mood = _as_score(item.mood_score)
                energy = _as_score(item.energy_level)
                sleep = _as_score(item.sleep_quality)
                if mood is not None:
                    row["mood"] = mood
                if energy is not None:
                    row["energy"] = energy
                if sleep is not None:
                    row["sleep_quality"] = sleep
                if "每日打卡" not in row["sources"]:
                    row["sources"].append("每日打卡")
            diaries = (
                session.query(DiaryEntry)
                .filter(DiaryEntry.user_id == user_id)
                .all()
            )
            for item in diaries:
                day = _as_day(item.entry_date)
                if not day or day < start or day > end:
                    continue
                row = _touch(day)
                mood = _as_score(item.mood)
                sleep = _as_score(item.sleep_quality)
                hours = _as_score(item.sleep_hours)
                if mood is not None:
                    row["mood"] = mood
                if sleep is not None:
                    row["sleep_quality"] = sleep
                if hours is not None:
                    row["sleep_hours"] = hours
                if "日记" not in row["sources"]:
                    row["sources"].append("日记")
        finally:
            session.close()
    except Exception:
        pass
    try:
        from app.database.db import get_db

        db = get_db()
        rows = db.execute(
            """SELECT date, mood, sleep_hours FROM care_status
               WHERE user_id = ? AND date >= ? AND date <= ?
               ORDER BY date ASC""",
            (user_id, start, end),
        ).fetchall()
        for item in rows:
            data = dict(item)
            day = _as_day(data.get("date"))
            if not day:
                continue
            row = _touch(day)
            mood = _as_score(data.get("mood"))
            hours = _as_score(data.get("sleep_hours"))
            if mood is not None and "mood" not in row:
                row["mood"] = mood
            if hours is not None:
                row["sleep_hours"] = hours
            if "状态记录" not in row["sources"]:
                row["sources"].append("状态记录")
    except Exception:
        pass
    return [by_day[key] for key in sorted(by_day)]


def _avg(values: list[float]) -> float | None:
    if not values:
        return None
    return round(sum(values) / len(values), 1)


def _metric_values(records: list[dict[str, Any]], key: str) -> list[float]:
    out = []
    for row in records:
        value = _as_score(row.get(key))
        if value is not None:
            out.append(value)
    return out


def summarize_status(records: list[dict[str, Any]]) -> dict[str, Any]:
    metrics = {}
    for key, label in SCORE_LABELS.items():
        values = _metric_values(records, key)
        metrics[key] = {
            "key": key,
            "label": label,
            "count": len(values),
            "average": _avg(values),
            "unit": "小时" if key == "sleep_hours" else "分",
        }
    recorded_days = len(records)
    return {
        "recorded_days": recorded_days,
        "metrics": metrics,
        "records": [
            {
                "date": row["date"],
                "mood": row.get("mood"),
                "sleep_quality": row.get("sleep_quality"),
                "energy": row.get("energy"),
                "sleep_hours": row.get("sleep_hours"),
                "sources": row.get("sources") or [],
            }
            for row in records
        ],
    }


def compare_status(
    records: list[dict[str, Any]],
    *,
    start: str,
    end: str,
) -> dict[str, Any]:
    """把节气窗口分成前后两段，只在两段都有真实分数时给出对照。"""
    summary = summarize_status(records)
    if not records:
        return {
            **summary,
            "empty": True,
            "can_compare": False,
            "empty_title": "还没有可对照的状态记录",
            "empty_message": EMPTY_STATUS,
            "comparison": None,
            "need_more_message": "",
        }
    ordered = sorted(records, key=lambda row: row["date"])
    mid_index = max(len(ordered) // 2, 1)
    early = ordered[:mid_index]
    later = ordered[mid_index:]
    mid = later[0]["date"] if later else (ordered[-1]["date"] if ordered else start)
    comparison_items = []
    for key, label in SCORE_LABELS.items():
        early_avg = _avg(_metric_values(early, key))
        later_avg = _avg(_metric_values(later, key))
        if early_avg is None or later_avg is None:
            continue
        delta = round(later_avg - early_avg, 1)
        if abs(delta) < 0.05:
            change = "前后两段记下的分数接近"
        elif delta > 0:
            change = f"后半段记下的平均分比前半段高 {delta:g}"
        else:
            change = f"后半段记下的平均分比前半段低 {abs(delta):g}"
        comparison_items.append({
            "key": key,
            "label": label,
            "early_average": early_avg,
            "later_average": later_avg,
            "delta": delta,
            "early_count": len(_metric_values(early, key)),
            "later_count": len(_metric_values(later, key)),
            "summary": f"{label}：前半段平均 {early_avg:g}，后半段平均 {later_avg:g}。{change}。这是你自己记下的分数，不是疗效评估。",
        })
    can_compare = bool(comparison_items)
    need_more = ""
    if not can_compare:
        need_more = (
            "已经看到你记下的状态，但前后两段还凑不齐同一项分数，所以先列出真实记录，不做对照。"
            "继续记录几天后，这里会显示前后对比。"
        )
    return {
        **summary,
        "empty": False,
        "can_compare": can_compare,
        "empty_title": "",
        "empty_message": "",
        "comparison": {
            "midpoint": mid,
            "early_days": len(early),
            "later_days": len(later),
            "items": comparison_items,
            "summary": "；".join(item["summary"] for item in comparison_items),
        } if can_compare else None,
        "need_more_message": need_more,
    }


def status_around(user_id: str, day: str, *, radius: int = 7) -> dict[str, Any]:
    """取某一天前后若干天的真实状态均值，供体质时间线叠加。"""
    try:
        center = date.fromisoformat(day[:10])
    except ValueError:
        return {
            "empty": True,
            "empty_message": EMPTY_STATUS,
            "metrics": {},
            "recorded_days": 0,
        }
    start = (center - timedelta(days=radius)).isoformat()
    end = (center + timedelta(days=radius)).isoformat()
    records = load_status_records(user_id, start, end)
    summary = summarize_status(records)
    if not records:
        return {
            "empty": True,
            "empty_message": "这次自测前后还没有睡眠、心情或精力记录。没有记录时不展示示例状态。",
            "metrics": summary["metrics"],
            "recorded_days": 0,
            "window": {"start": start, "end": end},
        }
    parts = []
    for key, label in SCORE_LABELS.items():
        metric = summary["metrics"][key]
        if metric["average"] is None:
            continue
        unit = metric["unit"]
        parts.append(f"{label}平均 {metric['average']:g}{unit}")
    return {
        "empty": False,
        "empty_message": "",
        "metrics": summary["metrics"],
        "recorded_days": summary["recorded_days"],
        "window": {"start": start, "end": end},
        "summary": "同期状态：" + "，".join(parts) + "。来自你自己的记录。",
    }
