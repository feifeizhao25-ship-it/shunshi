"""节气连续陪伴：按当前节气生成七日小计划、打卡回看与分享文案。

定位是「跟着节气过日子的自我管理陪伴」，内容只谈作息、饮食、动作和心情，
不构成医疗诊断。计划由现有节气生活资料编排，不调用模型。
"""
from __future__ import annotations

import re
from datetime import date, timedelta
from typing import Any

from app.services.solar_audience import filter_solar_term
from app.utils import solar_term_calendar

POSITIONING = "跟着节气过日子的自我管理陪伴"
DISCLAIMER = "以上内容仅供日常生活参考，不构成医疗诊断。"
SOURCE_NOTE = "计划条目来自暖时禾现有节气生活资料，按当前节气编排。"
AI_LABEL = "【本内容由 AI 生成】"

# 七日节奏：每天侧重不同，但仍落在作息、饮食、动作、心情四件事上。
_DAY_FOCUS = (
    ("把作息稳住", "今晚尽量按平时的时间休息，给自己一段不被打扰的安静。"),
    ("把饭桌换成应季", "今天的一餐优先用当季节气里常见的家常食材。"),
    ("让身体轻轻动起来", "选一项不勉强的日常动作，做完就停，不追求强度。"),
    ("给心情留一点空", "找十分钟只做一件小事：散步、喝茶或写下今天的感受。"),
    ("把白天过得有节律", "起床、吃饭、休息尽量落在差不多的时间。"),
    ("和家人分享一件小事", "把今天做到的一件小事告诉家人，不比较、不打分。"),
    ("回头看看这七天", "记下这几天真正做到的事，准备节气回看。"),
)


def _plain(text: str) -> str:
    """把节气资料里偏功效的说法收成生活用语。"""
    replacements = {
        "养肾藏精": "冬天注意休息和保暖",
        "适当进补": "饮食按日常饭量安排",
        "预防感冒": "天冷时注意添衣",
        "预防冻疮": "手脚容易冰凉时注意保暖",
        "温阳散寒": "饮食以温热家常为主",
        "温肾健脾": "作息规律，饭菜温热",
        "养肝护肝": "春天保持规律作息",
        "祛湿健脾": "饮食清淡，少油腻",
        "养心安神": "晚上给自己留一点安静时间",
        "调理气血": "起居保持平稳",
        "养肺润燥": "空气干燥时多喝温水",
        "健脾祛湿": "饭菜少油少甜",
        "清热利湿": "夏天饮食清淡",
        "补气养血": "三餐按时吃",
        "养阴清热": "夏天注意休息",
        "清热解暑": "天热时多喝温水、少暴晒",
        "消暑健脾": "夏天饮食清淡好消化",
        "清热解毒": "天热时饮食清淡",
        "润燥养肺": "秋天空气干燥时注意补水",
        "滋阴润肺": "秋天饮食温润",
        "补脾养肺": "秋天按时吃饭、注意休息",
        "养阴润燥": "秋天注意补水和休息",
        "滋补肝肾": "秋冬注意休息和保暖",
        "温补脾肾": "天冷时饮食温热、作息规律",
        "温补肾阳": "冬天注意保暖和休息",
        "温肾助阳": "冬天饮食温热、注意休息",
        "补肾温阳": "冬天注意保暖和休息",
    }
    out = text
    for src, dst in replacements.items():
        out = out.replace(src, dst)
    return out


def _pick(items: list[str], index: int, fallback: str) -> str:
    cleaned = [_plain(str(item)).strip() for item in items if str(item).strip()]
    if not cleaned:
        return fallback
    return cleaned[index % len(cleaned)]


def term_window(day: date) -> dict[str, Any]:
    name = solar_term_calendar.term_on(day)
    start = solar_term_calendar.term_start(day)
    next_name, next_start = solar_term_calendar.next_term(day)
    end = next_start - timedelta(days=1)
    remaining = (end - day).days
    return {
        "name": name,
        "start": start.isoformat(),
        "end": end.isoformat(),
        "next_name": next_name,
        "next_start": next_start.isoformat(),
        "days_remaining": remaining,
        "is_term_end": remaining <= 1,
    }


def _taboo_tokens(text: str | None) -> list[str]:
    if not text:
        return []
    parts = re.split(r"[，,、；;/\s]+", str(text))
    return [part.strip() for part in parts if len(part.strip()) >= 2]


def _filter_taboo_foods(foods: list[str], taboo_notes: str | None) -> tuple[list[str], list[str]]:
    tokens = _taboo_tokens(taboo_notes)
    if not tokens:
        return foods, []
    kept, removed = [], []
    for food in foods:
        if any(token in food or food in token for token in tokens):
            removed.append(food)
        else:
            kept.append(food)
    return kept, removed


def generate_seven_day_plan(
    term: dict,
    *,
    day: date,
    constitution: str | None = None,
    life_stage: str | None = None,
    archive: dict[str, Any] | None = None,
) -> dict[str, Any]:
    archive = dict(archive or {})
    constitution = constitution or archive.get("constitution")
    life_stage = life_stage or archive.get("life_stage")
    filtered = filter_solar_term(dict(term), constitution=constitution, life_stage=life_stage)
    window = term_window(day)
    foods = [str(item) for item in (filtered.get("foods") or [])]
    foods, removed_foods = _filter_taboo_foods(foods, archive.get("taboo_notes"))
    exercises = [str(item) for item in (filtered.get("exercises") or [])]
    suggestions = [str(item) for item in (filtered.get("suggestions") or [])]
    from app.services.solar_archive import archive_reasons

    reasons = archive_reasons(archive, term=filtered.get("name") or window["name"])
    climate_tip = archive.get("climate_tip")
    rest_habit = []
    if archive.get("sleep_time"):
        rest_habit.append(f"尽量在 {archive['sleep_time']} 前后休息")
    if archive.get("wake_time"):
        rest_habit.append(f"起床尽量靠近 {archive['wake_time']}")
    if archive.get("rest_notes"):
        rest_habit.append(str(archive["rest_notes"]))
    days = []
    for index in range(7):
        current = day + timedelta(days=index)
        focus_title, focus_hint = _DAY_FOCUS[index]
        food = _pick(foods, index, "家常应季饭菜")
        move = _pick(exercises, index, "晚饭后散步")
        hint = _plain(_pick(suggestions, index, "作息保持规律"))
        rest = f"第{index + 1}天作息：{_plain(hint)}。晚上给自己留出固定休息时间。"
        if rest_habit:
            rest += "结合你的作息：" + "，".join(rest_habit) + "。"
        if climate_tip:
            rest += f"当地气候提示：{climate_tip}。"
        diet = f"饮食：今天可以准备「{food}」一类的家常吃法，按自己的饭量即可。"
        if archive.get("diet_notes"):
            diet += f"你记下的饮食习惯：{archive['diet_notes']}。"
        if archive.get("taboo_notes"):
            diet += f"避开你记下的饮食禁忌：{archive['taboo_notes']}。"
        movement = f"动作：安排「{move}」，以轻松完成为准。"
        mood = f"心情：{focus_hint}"
        day_reason = reasons[index % len(reasons)] if reasons else f"现在是{window['name']}，按节气生活安排这一天。"
        days.append({
            "day": index + 1,
            "date": current.isoformat(),
            "focus": focus_title,
            "rest": rest,
            "diet": diet,
            "movement": movement,
            "mood": mood,
            "checkin_prompt": "今天这四件小事，做到一件就可以打卡。",
            "recommend_reason": day_reason,
            "actions": [
                {"key": "rest", "label": "作息", "text": rest},
                {"key": "diet", "label": "饮食", "text": diet},
                {"key": "movement", "label": "动作", "text": movement},
                {"key": "mood", "label": "心情", "text": mood},
            ],
        })
    notes = list(filtered.get("audience_notes") or [])
    if removed_foods:
        notes.append("按你记下的饮食禁忌，这次没有把「" + "、".join(removed_foods) + "」排进计划。这是生活提示，不是诊断。")
    used = {key: archive.get(key) for key in (
        "constitution", "life_stage", "province", "city", "zone",
        "support_time", "wake_time", "sleep_time", "rest_notes", "diet_notes", "taboo_notes",
    ) if archive.get(key)}
    return {
        "term": filtered.get("name") or window["name"],
        "emoji": filtered.get("emoji") or "",
        "window": window,
        "positioning": POSITIONING,
        "disclaimer": DISCLAIMER,
        "source": SOURCE_NOTE,
        "review_status": "沿用现有节气资料",
        "ai_generated": False,
        "days": days,
        "audience_notes": notes,
        "today": day.isoformat(),
        "recommend_reasons": reasons,
        "recommend_reason": reasons[0] if reasons else "",
        "archive_used": used,
        "checkin_actions": [
            {"key": "rest", "label": "作息"},
            {"key": "diet", "label": "饮食"},
            {"key": "movement", "label": "动作"},
            {"key": "mood", "label": "心情"},
        ],
    }


ACTION_LABELS = {"rest": "作息", "diet": "饮食", "movement": "动作", "mood": "心情"}


def parse_completed_items(raw: Any) -> list[str]:
    if isinstance(raw, list):
        items = raw
    elif isinstance(raw, str) and raw.strip():
        try:
            import json

            loaded = json.loads(raw)
        except (TypeError, ValueError):
            loaded = []
        items = loaded if isinstance(loaded, list) else []
    else:
        items = []
    allowed = []
    for item in items:
        key = str(item).strip()
        if key in ACTION_LABELS and key not in allowed:
            allowed.append(key)
    return allowed


def _highlight_for(row: dict[str, Any]) -> str:
    day = str(row.get("checkin_date") or "")
    items = parse_completed_items(row.get("completed_items"))
    feeling = str(row.get("feeling") or row.get("note") or "").strip()
    if items:
        labels = "、".join(ACTION_LABELS[key] for key in items)
        text = f"{day} 做到了：{labels}"
    else:
        text = f"{day} 完成了当日一键打卡"
    if feeling:
        text += f"。当时记下：{feeling}"
    return text


def build_review_card(
    plan: dict[str, Any],
    checkins: list[dict[str, Any]],
    status: dict[str, Any] | None = None,
    previous_compare: dict[str, Any] | None = None,
    streak_days: int = 0,
    milestones: list[dict[str, Any]] | None = None,
) -> dict[str, Any]:
    window = plan.get("window") or {}
    start = str(window.get("start") or "")
    end = str(window.get("end") or "")
    done_rows = [
        row for row in checkins
        if row.get("checkin_date") and (not start or start <= str(row["checkin_date"]) <= (end or "9999"))
    ]
    done_dates = sorted({str(row.get("checkin_date")) for row in done_rows})
    planned = [item["date"] for item in plan.get("days") or []]
    done_in_plan = [d for d in planned if d in done_dates]
    # 节气窗口内、七日计划之外的补记也算真实完成。
    extra_dates = [d for d in done_dates if d not in done_in_plan]
    all_done = done_in_plan + extra_dates
    term = plan.get("term") or ""
    status = status or {
        "empty": True,
        "can_compare": False,
        "empty_title": "还没有可对照的状态记录",
        "empty_message": "这一段时间还没有睡眠、心情或精力记录。去每日打卡或写一篇日记后，回看时才能对照你自己的状态。没有记录时不会补写示例分数，也不会画出示例曲线。",
        "comparison": None,
        "need_more_message": "",
        "recorded_days": 0,
        "metrics": {},
        "records": [],
    }
    if not all_done:
        summary = f"这个{term}还没有节气打卡记录。回看卡只统计你真正记下的日子，不会补写示例。"
        highlights: list[str] = []
    else:
        summary = f"这个{term}，你记下了 {len(all_done)} 天。下面是你真正完成的日子和当时做到的小事。"
        by_date = {str(row.get("checkin_date")): row for row in done_rows}
        highlights = [_highlight_for(by_date[d]) for d in all_done if d in by_date]
    previous_compare = previous_compare or {
        "empty": True,
        "can_compare": False,
        "previous_term": "",
        "empty_title": "上一节气还没有可对照的状态记录",
        "empty_message": "上一节气还没有睡眠、心情或精力记录。没有上一节气的真实记录时，这里不展示示例对照。",
        "need_more_message": "",
        "items": [],
        "summary": "",
    }
    previous_ready = bool(previous_compare.get("can_compare") and previous_compare.get("summary"))
    if status.get("empty"):
        status_line = status.get("empty_message") or ""
    elif status.get("can_compare") and status.get("comparison"):
        status_line = "这一节气前后，你自己记下的状态对照：" + str(status["comparison"].get("summary") or "")
        summary = summary + status_line
    elif previous_ready:
        # 上一节气已有可对照分数时，顶部摘要不再写「不做对照」。
        status_line = ""
    else:
        status_line = status.get("need_more_message") or "已经列出你记下的状态，样本还不够做前后对照。"
        summary = summary + status_line
    if previous_ready:
        previous_line = "与上一节气对照：" + str(previous_compare.get("summary") or "")
        if previous_line not in summary:
            summary = summary + previous_line
    elif previous_compare.get("empty"):
        previous_line = previous_compare.get("empty_message") or ""
    else:
        previous_line = previous_compare.get("need_more_message") or ""
    milestones = list(milestones or [])
    streak_days = max(int(streak_days or 0), 0)
    if streak_days > 0:
        summary = summary + f"目前已连续记下 {streak_days} 天。"
    speak = (
        f"这一节气我做到了什么。{summary}"
        + ("。" + "；".join(highlights) if highlights else "")
        + DISCLAIMER
    )
    share = (
        f"我在暖时禾记下了「{term}」的生活陪伴。"
        f"{summary}这是跟着节气过日子的自我管理记录，仅供家人看看近况。"
    )
    empty = not all_done and bool(status.get("empty"))
    return {
        "title": "这一节气我做到了什么",
        "term": term,
        "summary": summary if not empty else (
            f"这个{term}还没有节气打卡记录。回看卡只统计你真正记下的日子，不会补写示例。"
        ),
        "highlights": highlights,
        "checkin_count": len(all_done),
        "planned_days": len(planned),
        "empty": empty,
        "checkin_empty": not all_done,
        "is_term_end": bool(window.get("is_term_end")),
        "speak_text": speak if not empty else (
            f"这一节气我做到了什么。这个{term}还没有节气打卡记录。回看卡只统计你真正记下的日子，不会补写示例。"
            + DISCLAIMER
        ),
        "share_text": share,
        "share_title": f"{term}回看卡",
        "positioning": POSITIONING,
        "disclaimer": DISCLAIMER,
        "source": SOURCE_NOTE,
        "ai_generated": False,
        "voice_entry": "播报这张回看卡",
        "family_share_entry": "分享给家人",
        "status": status,
        "status_empty": bool(status.get("empty")),
        "status_empty_title": status.get("empty_title") or "",
        "status_empty_message": status.get("empty_message") or "",
        "can_compare_status": bool(status.get("can_compare")),
        "completed_items": [
            {
                "date": str(row.get("checkin_date")),
                "items": parse_completed_items(row.get("completed_items")),
                "labels": [ACTION_LABELS[key] for key in parse_completed_items(row.get("completed_items"))],
                "feeling": str(row.get("feeling") or row.get("note") or ""),
            }
            for row in done_rows
        ],
        "window": window,
        "previous_term": previous_compare,
        "previous_term_empty": bool(previous_compare.get("empty")),
        "previous_term_empty_title": previous_compare.get("empty_title") or "",
        "previous_term_empty_message": previous_compare.get("empty_message") or "",
        "can_compare_previous_term": bool(previous_compare.get("can_compare")),
        "previous_term_summary": previous_line,
        "streak_days": streak_days,
        "streak_label": f"已连续记下 {streak_days} 天" if streak_days > 0 else "还没有连续记录",
        "milestones": milestones,
        "milestones_empty": not milestones,
        "milestones_empty_message": (
            "还没有达到节律里程碑。记下今天的一件小事或一条状态后，这里只展示你真正达到的节点。"
            if not milestones else ""
        ),
    }
