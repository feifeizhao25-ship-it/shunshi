"""家庭成员档案与当季节气关怀。

每位成员的饮食、作息、禁忌单独保存在该成员自己的档案里，
查询一律按当前登录用户过滤，不读取其他家庭或其他账号的记录。
关怀内容只谈日常生活安排，不构成医疗诊断。
"""
from __future__ import annotations

import json
import re
from datetime import date
from typing import Any

from app.services.seasons_plans import DISCLAIMER, POSITIONING, generate_seven_day_plan
from app.utils import solar_term_calendar

PROFILE_KEYS = ("diet_notes", "rest_notes", "taboo_notes")
EMPTY_NO_PLAN = (
    "当前还没有开启家庭档。开启后可以建立家人档案，并按成员查看当季节气的饮食、作息和禁忌提醒。"
    "家庭人数上限与权益注册表一致，含购买者共 3 人。"
)
EMPTY_NO_MEMBERS = (
    "还没有家庭成员。添加家人后，可以为每位成员单独记下饮食、作息和禁忌，并查看当季节气关怀建议。"
)
SOURCE_NOTE = "节气关怀来自暖时禾现有节气生活资料，并结合该成员自己保存的饮食、作息和禁忌备注。"


def parse_profile(raw: Any) -> dict[str, str]:
    data: dict[str, Any]
    if isinstance(raw, dict):
        data = raw
    elif isinstance(raw, str) and raw.strip():
        try:
            loaded = json.loads(raw)
        except (json.JSONDecodeError, TypeError):
            loaded = {}
        data = loaded if isinstance(loaded, dict) else {}
    else:
        data = {}
    return {key: str(data.get(key) or "").strip() for key in PROFILE_KEYS}


def dump_profile(existing_raw: Any, updates: dict[str, str | None]) -> str:
    current: dict[str, Any]
    if isinstance(existing_raw, dict):
        current = dict(existing_raw)
    elif isinstance(existing_raw, str) and existing_raw.strip():
        try:
            loaded = json.loads(existing_raw)
        except (json.JSONDecodeError, TypeError):
            loaded = {}
        current = loaded if isinstance(loaded, dict) else {}
    else:
        current = {}
    profile = parse_profile(current)
    for key in PROFILE_KEYS:
        if key in updates and updates[key] is not None:
            profile[key] = str(updates[key]).strip()
    current.update(profile)
    return json.dumps(current, ensure_ascii=False)


def family_plan_enabled(session, user_id: str) -> bool:
    from app.services.membership_status import membership_status

    state = membership_status(session, user_id)
    return bool(state.get("active") and state.get("tier") == "family")


def empty_hint(*, plan_enabled: bool, member_count: int) -> str | None:
    if not plan_enabled:
        return EMPTY_NO_PLAN
    if member_count <= 0:
        return EMPTY_NO_MEMBERS
    return None


_DAY_REST_PREFIX = re.compile(r"^第\d+天作息[：:]")
_CARE_PREFIXES = ("饮食：", "饮食:", "作息：", "作息:", "禁忌：", "禁忌:", "动作：", "动作:", "心情：", "心情:")


def strip_care_prefixes(text: str) -> str:
    """去掉家人节气关怀里重复叠上的分类前缀，例如「饮食：饮食：」或「作息：第1天作息：」。"""
    cleaned = (text or "").strip()
    changed = True
    while cleaned and changed:
        changed = False
        for prefix in _CARE_PREFIXES:
            if cleaned.startswith(prefix):
                cleaned = cleaned[len(prefix):].lstrip()
                changed = True
        matched = _DAY_REST_PREFIX.match(cleaned)
        if matched:
            cleaned = cleaned[matched.end():].lstrip()
            changed = True
    return cleaned


def _plain_line(prefix: str, value: str, fallback: str) -> str:
    text = strip_care_prefixes(value.strip() or fallback)
    return f"{prefix}{text}"


def build_member_seasonal_care(
    member: dict[str, Any],
    *,
    day: date | None = None,
) -> dict[str, Any]:
    day = day or solar_term_calendar.beijing_today()
    term_name = solar_term_calendar.term_on(day)
    try:
        from app.router.solar_terms import get_solar_term_by_name

        term = get_solar_term_by_name(term_name) or {"name": term_name, "foods": [], "suggestions": []}
    except Exception:
        term = {"name": term_name, "foods": [], "suggestions": []}
    plan = generate_seven_day_plan(term, day=day)
    today = (plan.get("days") or [{}])[0]
    profile = parse_profile(member.get("health_data"))
    diet = _plain_line("饮食：", profile["diet_notes"], today.get("diet") or "今天可以准备家常应季饭菜。")
    rest = _plain_line("作息：", profile["rest_notes"], today.get("rest") or "今晚尽量按平时的时间休息。")
    taboo = _plain_line(
        "禁忌：",
        profile["taboo_notes"],
        "没有单独记下的禁忌。仍按这位家人自己的饮食习惯安排，不套用其他人的备注。",
    )
    name = str(member.get("member_name") or member.get("name") or "家人")
    speak = (
        f"{name}的{plan.get('term') or term_name}节气关怀。"
        f"{diet}{rest}{taboo}{DISCLAIMER}"
    )
    return {
        "member_id": member.get("id"),
        "member_name": name,
        "relation": member.get("relation") or "",
        "term": plan.get("term") or term_name,
        "diet": diet,
        "rest": rest,
        "taboo": taboo,
        "profile": profile,
        "speak_text": speak,
        "positioning": POSITIONING,
        "disclaimer": DISCLAIMER,
        "source": SOURCE_NOTE,
        "review_status": "沿用现有节气资料",
        "ai_generated": False,
        "voice_entry": "播报这位家人的节气关怀",
        "share_entry": "分享节气关怀海报",
    }
