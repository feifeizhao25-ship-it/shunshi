"""读取用户自己填写的档案维度，供节气七日计划个性化。

只用用户主动保存的体质、人生阶段、省份/城市、作息和饮食备注。
没填的字段不出现，也不猜测。内容只作生活安排参考，不构成医疗诊断。
"""
from __future__ import annotations

from typing import Any

from fastapi import Request

from app.services.home_cards import ZONE_TIPS, zone_for
from app.services.solar_audience import normalize_constitution
from app.utils import solar_term_calendar

DEFAULT_WAKE = "07:00"
DEFAULT_SLEEP = "22:30"


def _clock(value: Any) -> str | None:
    if value is None:
        return None
    text = str(value).strip()
    if not text:
        return None
    if len(text) >= 5 and text[2] == ":":
        return text[:5]
    return text


def load_archive(request: Request, user_id: str | None) -> dict[str, Any]:
    """汇总当前用户档案。读不到时返回空字典，计划保持通用编排。"""
    archive: dict[str, Any] = {
        "constitution": None,
        "life_stage": None,
        "province": None,
        "city": None,
        "zone": None,
        "climate_tip": None,
        "support_time": None,
        "wake_time": None,
        "sleep_time": None,
        "rest_notes": None,
        "diet_notes": None,
        "taboo_notes": None,
    }
    if not user_id:
        return archive
    try:
        from app.services import personal_home_service as phs
        from app.services.personal_profile import REGION_KEY, _read

        session = request.app.state.session_factory()
        try:
            prefs = phs.preferences(session, user_id) or {}
            archive["constitution"] = prefs.get("constitution")
            onboarding = phs._read(session, user_id, "profile:onboarding") or {}
            if isinstance(onboarding, dict):
                archive["life_stage"] = onboarding.get("life_stage") or None
                archive["support_time"] = (str(onboarding.get("support_time") or "").strip() or None)
            region = _read(session, user_id, REGION_KEY) or {}
            province = str(region.get("province") or "").strip() or None
            archive["province"] = province
            if province:
                archive["zone"] = zone_for(province)
            habits = phs._read(session, user_id, "profile:habits") or {}
            if isinstance(habits, dict):
                archive["diet_notes"] = str(habits.get("diet_notes") or "").strip() or archive["diet_notes"]
                archive["rest_notes"] = str(habits.get("rest_notes") or "").strip() or archive["rest_notes"]
                archive["taboo_notes"] = str(habits.get("taboo_notes") or "").strip() or archive["taboo_notes"]
                wake = _clock(habits.get("wake_time"))
                sleep = _clock(habits.get("sleep_time"))
                if wake:
                    archive["wake_time"] = wake
                if sleep:
                    archive["sleep_time"] = sleep
        finally:
            session.close()
    except Exception:
        pass
    try:
        from app.db.database import session_factory
        from app.models.user import User

        product = session_factory()
        try:
            row = product.get(User, user_id)
            if row is not None:
                city = str(getattr(row, "city", None) or "").strip() or None
                archive["city"] = city
                wake = _clock(getattr(row, "preferred_wake_time", None))
                sleep = _clock(getattr(row, "preferred_sleep_time", None))
                if wake and wake != DEFAULT_WAKE:
                    archive["wake_time"] = wake
                if sleep and sleep != DEFAULT_SLEEP:
                    archive["sleep_time"] = sleep
                if not archive["constitution"]:
                    archive["constitution"] = getattr(row, "constitution_type", None)
        finally:
            product.close()
    except Exception:
        pass
    try:
        from app.database.db import get_db
        from app.services.family_care import parse_profile

        db = get_db()
        rows = db.execute(
            """SELECT health_data, relation, user_id_member
               FROM family_relations
               WHERE user_id = ? OR user_id_member = ?""",
            (user_id, user_id),
        ).fetchall()
        for row in rows:
            data = dict(row)
            relation = str(data.get("relation") or "")
            member_uid = str(data.get("user_id_member") or "")
            if member_uid == user_id or relation in {"自己", "本人", "我"}:
                profile = parse_profile(data.get("health_data"))
                archive["diet_notes"] = profile.get("diet_notes") or archive["diet_notes"]
                archive["rest_notes"] = profile.get("rest_notes") or archive["rest_notes"]
                archive["taboo_notes"] = profile.get("taboo_notes") or archive["taboo_notes"]
                break
    except Exception:
        pass
    day = solar_term_calendar.beijing_today()
    try:
        from app.router.solar_terms import _test_clock_day

        pinned = _test_clock_day(request)
        if pinned:
            day = pinned
    except Exception:
        pass
    zone = archive.get("zone")
    if zone:
        season = solar_term_calendar.season_of(solar_term_calendar.term_on(day))
        archive["climate_tip"] = (ZONE_TIPS.get(zone) or {}).get(season)
    archive["constitution"] = normalize_constitution(archive.get("constitution")) or archive.get("constitution")
    return archive


def archive_reasons(archive: dict[str, Any], *, term: str) -> list[str]:
    """把真正用到的档案维度写成推荐理由。没有填写的维度不编造。"""
    reasons: list[str] = [f"现在是{term}，七日计划按这个节气的作息、饮食、动作和心情来安排。"]
    cons = archive.get("constitution")
    if cons:
        reasons.append(f"结合你填写的体质倾向「{cons}」，饮食和动作按生活提示来安排，不是诊断。")
    stage = archive.get("life_stage")
    if stage:
        reasons.append(f"结合你填写的人生阶段「{stage}」，计划避开不适合这个阶段的安排。")
    province = archive.get("province")
    city = archive.get("city")
    zone = archive.get("zone")
    climate = archive.get("climate_tip")
    place = "、".join(part for part in (city, province) if part)
    if place and zone:
        tip = f"{climate}。" if climate else ""
        reasons.append(f"结合你所在的{place}（{zone}气候带），{tip}作息和出行按当地季节来提醒。")
    elif place:
        reasons.append(f"结合你所在的{place}，计划按当地节气生活来安排。")
    rest_bits = []
    if archive.get("wake_time"):
        rest_bits.append(f"起床大约 {archive['wake_time']}")
    if archive.get("sleep_time"):
        rest_bits.append(f"休息大约 {archive['sleep_time']}")
    if archive.get("support_time"):
        rest_bits.append(f"你更方便的陪伴时段是{archive['support_time']}")
    if archive.get("rest_notes"):
        rest_bits.append(str(archive["rest_notes"]))
    if rest_bits:
        reasons.append("结合你保存的作息习惯：" + "；".join(rest_bits) + "。")
    if archive.get("diet_notes"):
        reasons.append(f"结合你记下的饮食习惯：{archive['diet_notes']}。")
    if archive.get("taboo_notes"):
        reasons.append(f"结合你记下的饮食禁忌：{archive['taboo_notes']}。计划里会避开这些，仍不是医疗建议。")
    return reasons
