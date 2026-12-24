"""节气连续陪伴：按当前节气生成七日小计划、打卡回看与分享文案。

定位是「跟着节气过日子的自我管理陪伴」，内容只谈作息、饮食、动作和心情，
不构成医疗诊断。计划由现有节气生活资料编排，不调用模型。
"""
from __future__ import annotations

from datetime import date, timedelta
from typing import Any

from app.services.solar_audience import filter_solar_term
from app.utils import solar_term_calendar

POSITIONING = "跟着节气过日子的自我管理陪伴"
DISCLAIMER = "以上内容仅供日常生活参考，不构成医疗诊断。"
SOURCE_NOTE = "计划条目来自顺时现有节气生活资料，按当前节气编排。"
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


def generate_seven_day_plan(
    term: dict,
    *,
    day: date,
    constitution: str | None = None,
    life_stage: str | None = None,
) -> dict[str, Any]:
    filtered = filter_solar_term(dict(term), constitution=constitution, life_stage=life_stage)
    window = term_window(day)
    foods = [str(item) for item in (filtered.get("foods") or [])]
    exercises = [str(item) for item in (filtered.get("exercises") or [])]
    suggestions = [str(item) for item in (filtered.get("suggestions") or [])]
    days = []
    for index in range(7):
        current = day + timedelta(days=index)
        focus_title, focus_hint = _DAY_FOCUS[index]
        food = _pick(foods, index, "家常应季饭菜")
        move = _pick(exercises, index, "晚饭后散步")
        hint = _plain(_pick(suggestions, index, "作息保持规律"))
        days.append({
            "day": index + 1,
            "date": current.isoformat(),
            "focus": focus_title,
            "rest": f"第{index + 1}天作息：{_plain(hint)}。晚上给自己留出固定休息时间。",
            "diet": f"饮食：今天可以准备「{food}」一类的家常吃法，按自己的饭量即可。",
            "movement": f"动作：安排「{move}」，以轻松完成为准。",
            "mood": f"心情：{focus_hint}",
            "checkin_prompt": "今天这四件小事，做到一件就可以打卡。",
        })
    notes = list(filtered.get("audience_notes") or [])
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
    }


def build_review_card(
    plan: dict[str, Any],
    checkins: list[dict[str, Any]],
) -> dict[str, Any]:
    done_dates = sorted({str(row.get("checkin_date")) for row in checkins if row.get("checkin_date")})
    planned = [item["date"] for item in plan.get("days") or []]
    done_in_plan = [d for d in planned if d in done_dates]
    term = plan.get("term") or ""
    if not done_in_plan:
        summary = f"这个{term}还没有节气打卡记录。回看卡只统计你真正记下的日子，不会补写示例。"
        highlights: list[str] = []
    else:
        summary = f"这个{term}，你记下了 {len(done_in_plan)} 天。下面是你真正完成的日子。"
        highlights = [f"{d} 完成了当日一键打卡" for d in done_in_plan]
    speak = (
        f"这一节气我做到了什么。{summary}"
        + ("。" + "；".join(highlights) if highlights else "")
        + DISCLAIMER
    )
    share = (
        f"我在顺时记下了「{term}」的生活陪伴。"
        f"{summary}这是跟着节气过日子的自我管理记录，仅供家人看看近况。"
    )
    window = plan.get("window") or {}
    return {
        "title": "这一节气我做到了什么",
        "term": term,
        "summary": summary,
        "highlights": highlights,
        "checkin_count": len(done_in_plan),
        "planned_days": len(planned),
        "empty": not done_in_plan,
        "is_term_end": bool(window.get("is_term_end")),
        "speak_text": speak,
        "share_text": share,
        "share_title": f"{term}回看卡",
        "positioning": POSITIONING,
        "disclaimer": DISCLAIMER,
        "source": SOURCE_NOTE,
        "ai_generated": False,
        "voice_entry": "播报这张回看卡",
        "family_share_entry": "分享给家人",
    }
