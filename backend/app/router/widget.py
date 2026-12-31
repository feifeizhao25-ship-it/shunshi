"""
暖时禾 — 桌面小组件 API (shunshi-widget)
iOS/Android桌面小组件数据接口
"""

from fastapi import APIRouter, Query, Request
from typing import Optional
from datetime import datetime, date

router = APIRouter(prefix="/api/v1/widget", tags=["widget"])

WIDGET_TYPES = [
    {"id": "solar_term", "name": "节气倒计时", "sizes": ["small", "medium"], "description": "显示当前节气及日常安排"},
    {"id": "today_companion", "name": "今日陪伴", "sizes": ["small", "medium"], "description": "显示当前节气、今日一件事和连续记录天数"},
    {"id": "daily_tip", "name": "每日生活提示", "sizes": ["small", "medium", "large"], "description": "每日一条生活小提示"},
    {"id": "water_tracker", "name": "饮水进度", "sizes": ["small"], "description": "显示今日饮水量进度"},
    {"id": "constitution_tip", "name": "体质生活提示", "sizes": ["medium"], "description": "根据自测倾向显示当日生活建议"},
    {"id": "checkin_streak", "name": "已记下的天数", "sizes": ["small"], "description": "显示已记下的天数"},
    {"id": "shichen", "name": "时辰作息", "sizes": ["small", "medium"], "description": "当前时辰的作息提示"},
]

DAILY_TIPS = [
    "立春之后，宜保持心情舒畅，饮食按日常饭量安排",
    "每日饮水应根据体重调整，一般成人约1500-1700ml",
    "晚上尽量在固定时间休息，给自己一段不被打扰的安静",
    "晚饭后可以轻松散步，以舒适完成为准",
    "顺应节气安排日常饮食，是跟着节气过日子的一种方式",
    "情绪起伏时，先停一停，喝口温水再继续手头的事",
    "八段锦每日15分钟，以轻松完成为准，不追求强度",
]

SOLAR_TERMS_MINI = {
    "lichun": {"name": "立春", "date_typical": "2月4日", "key_tip": "春天保持规律作息"},
    "yushui": {"name": "雨水", "date_typical": "2月19日", "key_tip": "饮食清淡，少油腻"},
    "jingzhe": {"name": "惊蛰", "date_typical": "3月6日", "key_tip": "情绪起伏时先停一停"},
    "chunfen": {"name": "春分", "date_typical": "3月21日", "key_tip": "作息保持平稳，注意保暖"},
}


def _get_current_shichen_code() -> str:
    hour = datetime.now().hour
    if 23 <= hour or hour < 1: return "zi"
    if 1 <= hour < 3: return "chou"
    if 3 <= hour < 5: return "yin"
    if 5 <= hour < 7: return "mao"
    if 7 <= hour < 9: return "chen"
    if 9 <= hour < 11: return "si"
    if 11 <= hour < 13: return "wu"
    if 13 <= hour < 15: return "wei"
    if 15 <= hour < 17: return "shen"
    if 17 <= hour < 19: return "you"
    if 19 <= hour < 21: return "xu"
    return "hai"


SHICHEN_MINI = {
    "zi": {"name": "子时", "tip": "夜深了，适合放下手头的事去休息"},
    "chou": {"name": "丑时", "tip": "继续安睡，让身体慢慢恢复"},
    "yin": {"name": "寅时", "tip": "天快亮时注意保暖"},
    "mao": {"name": "卯时", "tip": "起床后先喝一杯温水"},
    "chen": {"name": "辰时", "tip": "按时吃早餐"},
    "si": {"name": "巳时", "tip": "上午适合专注手头的事"},
    "wu": {"name": "午时", "tip": "中午可以稍作休息"},
    "wei": {"name": "未时", "tip": "适量喝水，继续日常安排"},
    "shen": {"name": "申时", "tip": "下午适合把事情收一收"},
    "you": {"name": "酉时", "tip": "傍晚可以轻松走动"},
    "xu": {"name": "戌时", "tip": "晚上和家人待一会儿"},
    "hai": {"name": "亥时", "tip": "准备休息，把灯光调暗"},
}


def _maybe_user(request: Request) -> str | None:
    auth = request.headers.get("authorization") or ""
    if not auth.lower().startswith("bearer "):
        return None
    try:
        from app.deps import get_settings
        from app.security import verify_token

        return verify_token(get_settings(request), auth.split(" ", 1)[1].strip())
    except Exception:
        return None


@router.get("/types", summary="小组件类型列表")
async def list_widget_types():
    return {"success": True, "data": {"widgets": WIDGET_TYPES}}


@router.get("/data/solar-term", summary="节气小组件数据")
async def get_solar_term_widget():
    # 节气查天文计算的节气表（北京时间）；以前按月份分 4 档，大半年都显示「节气」两个字
    from app.utils import solar_term_calendar

    today = solar_term_calendar.beijing_today()
    name = solar_term_calendar.term_on(today)
    term = next((t for t in SOLAR_TERMS_MINI.values() if t["name"] == name),
                {"name": name, "date_typical": "", "key_tip": "顺应节气，规律作息"})
    return {
        "success": True,
        "data": {
            "current_solar_term": term["name"],
            "key_tip": term["key_tip"],
            "date": today.isoformat()
        }
    }


@router.get("/data/today", summary="今日陪伴小组件：真实计划与打卡")
async def get_today_companion_widget(request: Request):
    from app.router.solar_companion import _checkins, _plan_for, _today
    from app.services.widget_snapshot import build_today_widget_snapshot

    day = _today(request)
    user_id = _maybe_user(request)
    plan = None
    checkins: list[dict] = []
    try:
        plan = _plan_for(request, None, None, user_id=user_id)
        if user_id:
            from app.router.solar_companion import _all_checkins

            checkins = _all_checkins(user_id)
    except Exception:
        plan = None
        checkins = []
    snapshot = build_today_widget_snapshot(
        day=day,
        plan=plan,
        checkins=checkins,
        signed_in=bool(user_id),
    )
    return {"success": True, "data": snapshot}


@router.get("/data/daily-tip", summary="每日提示小组件")
async def get_daily_tip_widget():
    day_of_year = date.today().timetuple().tm_yday
    tip = DAILY_TIPS[day_of_year % len(DAILY_TIPS)]
    return {
        "success": True,
        "data": {
            "tip": tip,
            "date": date.today().isoformat()
        }
    }


@router.get("/data/shichen", summary="时辰小组件数据")
async def get_shichen_widget():
    code = _get_current_shichen_code()
    shichen = SHICHEN_MINI[code]
    return {
        "success": True,
        "data": {
            "current_time": datetime.now().strftime("%H:%M"),
            "shichen_code": code,
            "shichen_name": shichen["name"],
            "tip": shichen["tip"]
        }
    }


@router.get("/data/water-tracker", summary="饮水进度小组件")
async def get_water_widget(
    user_id: str = Query(..., description="用户ID"),
    today_ml: int = Query(0, description="今日饮水量(ml)"),
    goal_ml: int = Query(1700, description="目标饮水量(ml)")
):
    progress = min(100, round(today_ml / goal_ml * 100)) if goal_ml > 0 else 0
    return {
        "success": True,
        "data": {
            "today_ml": today_ml,
            "goal_ml": goal_ml,
            "progress_pct": progress,
            "remaining_ml": max(0, goal_ml - today_ml),
            "status": "达标" if today_ml >= goal_ml else f"还差{goal_ml - today_ml}ml"
        }
    }


@router.get("/data/checkin-streak", summary="已记下天数小组件")
async def get_checkin_widget(
    user_id: str = Query(...),
    streak_days: int = Query(0)
):
    if streak_days >= 100:
        badge = "冬雪勋章"
    elif streak_days >= 30:
        badge = "秋月勋章"
    elif streak_days >= 7:
        badge = "春芽勋章"
    else:
        badge = None
    return {
        "success": True,
        "data": {
            "streak_days": streak_days,
            "badge": badge,
            "motivation": f"已坚持{streak_days}天！" if streak_days > 0 else "开始今日打卡吧！"
        }
    }
