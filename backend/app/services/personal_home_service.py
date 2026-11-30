"""Database side of the personalised home: reads what the user entered/did, calls the pure engine, remembers what was shown."""

from __future__ import annotations

import json
import re
from datetime import date, datetime, timedelta, timezone
from typing import Optional
from zoneinfo import ZoneInfo

from sqlalchemy.orm import Session

from ..simple_models import UserSetting
from ..utils import cn_calendar, solar_term_calendar
from . import home_cards, personal_home as ph

SEEN_KEY = "behavior:seen_cards"
PERSONALIZATION_KEY = "profile:personalization"
CONSTITUTION_KEY = "profile:constitution"
NOT_RECOMMEND_KEY = "profile:not_recommend"
SEEN_KEEP_DAYS = 30
CN_TZ = ZoneInfo("Asia/Shanghai")


def _read(session: Session, user_id: str, key: str):
    row = session.get(UserSetting, {"user_id": user_id, "key": key})
    if not row:
        return None
    try:
        return json.loads(row.value)
    except (TypeError, ValueError):
        return None


def _write(session: Session, user_id: str, key: str, value) -> None:
    session.merge(UserSetting(user_id=user_id, key=key, value=json.dumps(value, ensure_ascii=False)))


def set_preferences(session: Session, user_id: str, *, enabled: Optional[bool] = None, constitution: Optional[str] = None,
                    clear_constitution: bool = False) -> dict:
    if enabled is not None:
        _write(session, user_id, PERSONALIZATION_KEY, {"enabled": bool(enabled)})
    if clear_constitution:
        session.merge(UserSetting(user_id=user_id, key=CONSTITUTION_KEY, value="null"))
    elif constitution is not None:
        if constitution not in ph.CONSTITUTIONS:
            raise ValueError("unknown constitution label")
        _write(session, user_id, CONSTITUTION_KEY, {"label": constitution})
    session.commit()
    return preferences(session, user_id)


def not_recommend(session: Session, user_id: str, card_id: str) -> dict:
    """用户点「不再推荐」：只记下这张卡，下次个性化首页不再放它。"""
    card_id = (card_id or "").strip()
    if not card_id or len(card_id) > 64:
        raise ValueError("unknown card")
    current = [item for item in (_read(session, user_id, NOT_RECOMMEND_KEY) or []) if isinstance(item, str)]
    if card_id not in current:
        current.append(card_id)
    _write(session, user_id, NOT_RECOMMEND_KEY, current)
    session.commit()
    return {"not_recommend": current}


def not_recommend_ids(session: Session, user_id: str) -> set[str]:
    raw = _read(session, user_id, NOT_RECOMMEND_KEY) or []
    return {item for item in raw if isinstance(item, str)}


def hide_not_recommended(board: dict, hidden: set[str]) -> dict:
    """关掉个性化之后不在这里过滤，好让首页和那套非个性化默认卡片保持一致。"""
    if not hidden or not (board.get("personalization") or {}).get("enabled"):
        return board
    cards = [card for card in board.get("cards") or [] if card.get("id") not in hidden]
    hero = board.get("hero")
    if isinstance(hero, dict) and hero.get("id") in hidden:
        hero = cards[0] if cards else None
    return dict(board, cards=cards, hero=hero)


def _paid_tier(session: Session, user_id: str) -> Optional[str]:
    try:
        from .membership_status import membership_status
        state = membership_status(session, user_id)
    except Exception:
        return None
    if state.get("active") and state.get("plan") not in (None, "free"):
        return state.get("plan")
    return None


def _recent_mood(session: Session, user_id: str) -> Optional[str]:
    try:
        from sqlalchemy import select
        from ..simple_models import Reflection
        row = session.execute(
            select(Reflection).where(Reflection.user_id == user_id).order_by(Reflection.created_at.desc())
        ).scalars().first()
    except Exception:
        return None
    text = (row.mood if row else "") or ""
    if any(word in text for word in ("低", "难过", "焦虑", "low", "sad")):
        return "low"
    return None


def preferences(session: Session, user_id: str) -> dict:
    flag = _read(session, user_id, PERSONALIZATION_KEY) or {}
    cons = (_read(session, user_id, CONSTITUTION_KEY) or {}).get("label")
    return {"personalization_enabled": flag.get("enabled", True), "constitution": cons,
            "constitution_options": list(ph.CONSTITUTIONS)}


_FIXED_OFFSET = re.compile(r"^UTC([+-])(\d{2}):(\d{2})$")
TEST_CLOCK_HEADER = "x-shunshi-test-now"
_TEST_ENVS = {"test", "testing"}


def test_clock(request, settings) -> Optional[datetime]:
    """测试环境才接受的时钟。生产环境忽略该头，也不提供绕过登录的入口。"""
    if getattr(settings, "env", "") not in _TEST_ENVS:
        return None
    headers = getattr(request, "headers", None)
    raw = ""
    if headers is not None:
        raw = headers.get(TEST_CLOCK_HEADER, "") or ""
    raw = raw.strip()
    if not raw:
        return None
    try:
        parsed = datetime.fromisoformat(raw)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=CN_TZ)
    return parsed.astimezone(timezone.utc)


def local_now(is_global: bool, tz_name: Optional[str], now_utc: Optional[datetime] = None) -> datetime:
    now_utc = now_utc or datetime.now(timezone.utc)
    if not is_global:
        return now_utc.astimezone(CN_TZ)
    if not tz_name:
        return now_utc
    fixed = _FIXED_OFFSET.match(tz_name.strip())
    if fixed:  # apps without an IANA name send their UTC offset, e.g. "UTC+05:30"
        minutes = int(fixed.group(2)) * 60 + int(fixed.group(3))
        if minutes <= 14 * 60:
            return now_utc.astimezone(timezone(timedelta(minutes=minutes if fixed.group(1) == "+" else -minutes)))
        return now_utc
    try:
        return now_utc.astimezone(ZoneInfo(tz_name))
    except Exception:
        return now_utc


def domestic_season(day: date) -> str:
    """Solar-term season for the domestic home. Same table as the client capsule."""
    term = solar_term_calendar.term_on(day)
    label = solar_term_calendar.season_of(term)
    return {"春": "spring", "夏": "summer", "秋": "autumn", "冬": "winter"}[label]


_ANSWER_KEYS = ("help_goal", "feeling", "support_time", "life_stage")


def has_personal_answers(session: Session, user_id: str) -> bool:
    """True when the person has told us something the home can rank on."""
    onboarding = _read(session, user_id, home_cards.ONBOARDING_KEY) or {}
    return any(str(onboarding.get(key) or "").strip() for key in _ANSWER_KEYS)


def load_profile(session: Session, user_id: str, *, lang: str, is_global: bool, day: date, hemisphere: str) -> ph.Profile:
    onboarding = _read(session, user_id, home_cards.ONBOARDING_KEY) or {}
    goals = ph.goals_from_text(" ".join(str(onboarding.get(k) or "") for k in ("help_goal", "feeling")))
    flag = _read(session, user_id, PERSONALIZATION_KEY) or {}
    cons = None if is_global else (_read(session, user_id, CONSTITUTION_KEY) or {}).get("label")
    if is_global:
        season = ph.season_of(day, hemisphere)
    else:
        # 国内季节跟节气表走（立冬起算冬），不用公历月份桶（11 月仍会被算成秋）。
        season = domestic_season(day)
    from .age_policy import read_group

    region = _read(session, user_id, home_cards.REGION_KEY) or {}
    province = region.get("province") if isinstance(region, dict) else None
    zone = home_cards.zone_for(province) if province and not is_global else None
    tier = _paid_tier(session, user_id) if not is_global else None
    mood = _recent_mood(session, user_id) if not is_global else None
    return ph.Profile(
        lang=lang, goals=goals, support_time=ph.time_from_text(str(onboarding.get("support_time") or "")),
        constitution=cons if cons in ph.CONSTITUTIONS else None, life_stage=onboarding.get("life_stage"),
        age_group=read_group(session, user_id, day), season=season, zone=zone,
        membership_tier=tier, recent_mood=mood, enabled=flag.get("enabled", True),
    )


def progress_days(user_id: str) -> set:
    """「记录」「成就」页那套进度（gamification）里，这个用户打过卡或写过日记的日子。

    首页的连续天数 / 一周打卡条以前只看 /personalization/action/complete 的行为记录，写了日记首页仍是 0 天，
    「我的」页却显示养生天数 1——两套进度互相不认。现在首页把这些日子也算作「当天做过一件小事」。
    读不到（表不在、库连不上）时返回空集合，首页照常出，只是少了这部分日子。
    """
    try:
        from ..db.database import session_factory
        from ..router.gamification import activity_days
    except Exception:
        return set()
    db = session_factory()
    try:
        days = activity_days(db, user_id)
        return set(days.get("checkin") or set()) | set(days.get("journal") or set())
    except Exception:
        db.rollback()
        return set()
    finally:
        db.close()


def load_activity(session: Session, user_id: str, tz) -> ph.Activity:
    log = _read(session, user_id, home_cards.ACTION_LOG_KEY) or []
    completed = []
    for item in log:
        if item.get("completed") and item.get("at"):
            cat = str(item.get("action_type") or "")
            completed.append((_category(cat), datetime.fromtimestamp(item["at"], tz)))
    # 打卡 / 日记的日子按当天中午记一条「journal」，只影响连续天数、一周打卡条和里程碑，不会让某类卡片加分。
    logged = {at.date() for _, at in completed}
    for d in sorted(progress_days(user_id)):
        if d not in logged:
            completed.append(("journal", datetime(d.year, d.month, d.day, 12, tzinfo=tz)))
    seen = []
    for item in _read(session, user_id, SEEN_KEY) or []:
        try:
            seen.append((item["id"], date.fromisoformat(item["day"])))
        except (KeyError, ValueError):
            continue
    return ph.Activity(completed=completed, seen=seen)


def _category(action_type: str) -> str:
    t = action_type.lower()
    for words, g in ph.GOAL_WORDS:
        if any(w in t for w in words):
            return {"sleep": "sleep", "breathing": "breathing", "exercise": "exercise", "family": "family", "mood": "mood", "food": "food"}[g]
    return t or "other"


def remember_shown(session: Session, user_id: str, day: date, card_ids: list) -> None:
    kept = []
    for item in _read(session, user_id, SEEN_KEY) or []:
        try:
            if item["day"] != day.isoformat() and (day - date.fromisoformat(item["day"])).days <= SEEN_KEEP_DAYS:
                kept.append(item)
        except (KeyError, ValueError):
            continue
    kept += [{"id": cid, "day": day.isoformat()} for cid in card_ids if cid in ph.BY_ID]
    _write(session, user_id, SEEN_KEY, kept)
    session.commit()


def build(session: Session, user_id: str, *, lang: str, is_global: bool, hemisphere: str = "north",
          tz_name: Optional[str] = None, now_utc: Optional[datetime] = None, record: bool = True) -> dict:
    now = local_now(is_global, tz_name, now_utc)
    day = now.date()
    profile = load_profile(session, user_id, lang=lang, is_global=is_global, day=day, hemisphere=hemisphere)
    activity = load_activity(session, user_id, now.tzinfo)
    anchors: list = []
    daytype = "weekend" if day.weekday() >= 5 else "weekday"
    if not is_global:
        base = home_cards.build_dashboard(session, user_id, day)
        kind, _ = cn_calendar.day_kind(day)
        daytype = "weekend" if kind in (cn_calendar.HOLIDAY, "weekend") else "weekday"
        if profile.enabled:
            anchors = [c for c in base["suggestions"] if c["id"] in ("day_makeup", "day_back_to_work", "day_holiday", "day_first_workday", "term", "region")]
        else:
            # 算法推荐规定第 17 条：关闭后不再按个人特征给卡片，只留当天的通用节气/假期卡。
            anchors = home_cards.nonpersonalized_cards(day)
    profile.recent_checkin = any(0 <= (day - at.date()).days <= 2 for _, at in activity.completed)
    board = ph.compose(profile, activity, user_id, now, daytype, extra_cards=anchors)
    if is_global and profile.enabled and not has_personal_answers(session, user_id):
        # No profile yet: do not fill the international home with generic cards that look chosen for this person.
        board = dict(
            board,
            cards=[],
            hero=None,
            personalization={
                "enabled": True,
                "used": [],
                "note": "Add a goal or a time you want company, and this page will choose a few small actions.",
            },
        )
    if record and profile.enabled:
        remember_shown(session, user_id, day, [c["id"] for c in board["cards"]])
    board["date"] = day.isoformat()
    board["time_of_day"] = ph.time_bucket(now.hour)
    return board


def with_library_card(session: Session, user_id: str, board: dict) -> dict:
    """国内版个性化首页：资料库有「新增/更新」或匹配度很高的一篇时，在首页多放一张卡（紧跟在第一张日历/节气卡之后）。

    不改变 hero、不重复记录「已展示」；用户关了首页个性化、关了资料库推荐、或资料库里没有已审核的条目时，原样返回。
    资料库出任何问题都不能影响首页，所以吞掉异常并记日志。
    """
    if not (board.get("personalization") or {}).get("enabled"):
        return board
    try:
        from ..library import service as library_service

        card = library_service.home_card(session, user_id, date.fromisoformat(board["date"]), "zh")
    except Exception:  # noqa: BLE001
        import logging

        logging.getLogger(__name__).warning("library home card skipped", exc_info=True)
        return board
    if not card:
        return board
    cards = [c for c in board["cards"] if c.get("id") != card["id"]]
    cards.insert(min(1, len(cards)), card)
    return dict(board, cards=cards)
