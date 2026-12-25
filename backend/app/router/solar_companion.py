"""节气连续陪伴：七日小计划、每日一键打卡、节气回看卡。"""
from __future__ import annotations

import uuid
from datetime import date, datetime
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from pydantic import BaseModel, Field

from app.database.db import get_db
from app.deps import current_user
from app.router.solar_terms import _resolve_audience, _test_clock_day, get_current_solar_term
from app.services.seasons_plans import build_review_card, generate_seven_day_plan
from app.utils import solar_term_calendar

router = APIRouter(prefix="/api/v1/solar-companion", tags=["节气陪伴"])


class CheckinRequest(BaseModel):
    plan_date: Optional[str] = Field(None, description="打卡日期，默认今天")
    note: Optional[str] = Field(None, max_length=200)


def _today(request: Request) -> date:
    return _test_clock_day(request) or solar_term_calendar.beijing_today()


def _ensure_tables() -> None:
    db = get_db()
    db.executescript(
        """
        CREATE TABLE IF NOT EXISTS solar_companion_checkins (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            term_name TEXT NOT NULL,
            checkin_date TEXT NOT NULL,
            note TEXT DEFAULT '',
            created_at TEXT DEFAULT (datetime('now')),
            UNIQUE(user_id, term_name, checkin_date)
        );
        CREATE INDEX IF NOT EXISTS idx_solar_companion_user
            ON solar_companion_checkins(user_id, term_name);
        """
    )
    db.commit()


_ensure_tables()


def _plan_for(request: Request, constitution: Optional[str], life_stage: Optional[str]) -> dict:
    day = _today(request)
    term = get_current_solar_term(day)
    cons, stage = _resolve_audience(request, constitution, life_stage)
    return generate_seven_day_plan(term, day=day, constitution=cons, life_stage=stage)


def _checkins(user_id: str, term_name: str) -> list[dict]:
    db = get_db()
    rows = db.execute(
        """SELECT id, user_id, term_name, checkin_date, note, created_at
           FROM solar_companion_checkins
           WHERE user_id = ? AND term_name = ?
           ORDER BY checkin_date ASC""",
        (user_id, term_name),
    ).fetchall()
    return [dict(row) for row in rows]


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


@router.get("/plan", summary="当前节气七日小计划")
async def get_plan(
    request: Request,
    constitution: Optional[str] = Query(None),
    life_stage: Optional[str] = Query(None),
):
    plan = _plan_for(request, constitution, life_stage)
    user_id = _maybe_user(request)
    checked = []
    if user_id:
        checked = [row["checkin_date"] for row in _checkins(user_id, plan["term"])]
        try:
            from app.services.followup_scheduler import FollowUpScheduler

            FollowUpScheduler().create_solar_term_plan_reminder(user_id, term_name=plan["term"])
        except Exception:
            pass
    today = plan["today"]
    return {
        "success": True,
        "data": {
            **plan,
            "checked_dates": checked,
            "today_checked": today in checked,
            "checkin_label": "今日已打卡" if today in checked else "一键打卡",
        },
    }


@router.post("/checkin", summary="节气小计划一键打卡")
async def checkin(
    request: Request,
    body: CheckinRequest,
    user_id: str = Depends(current_user),
):
    plan = _plan_for(request, None, None)
    day = body.plan_date or plan["today"]
    try:
        date.fromisoformat(day)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail="打卡日期格式不正确") from exc
    planned = {item["date"] for item in plan["days"]}
    window = plan["window"]
    start = window["start"]
    end = window["end"]
    if day < start or day > end:
        raise HTTPException(status_code=400, detail="只能为当前节气期间的日期打卡")
    if day not in planned and day != plan["today"]:
        # 七日计划从今天起算；节气内更早的日子仍允许补记当天。
        if day > plan["today"]:
            raise HTTPException(status_code=400, detail="还没到这一天，不能提前打卡")
    db = get_db()
    checkin_id = uuid.uuid4().hex
    try:
        db.execute(
            """INSERT INTO solar_companion_checkins
               (id, user_id, term_name, checkin_date, note)
               VALUES (?, ?, ?, ?, ?)
               ON CONFLICT(user_id, term_name, checkin_date) DO UPDATE SET
                 note = excluded.note""",
            (checkin_id, user_id, plan["term"], day, (body.note or "").strip()),
        )
        db.commit()
    except Exception as exc:
        db.rollback()
        raise HTTPException(status_code=500, detail="打卡没有保存成功，请稍后重试") from exc
    return {
        "success": True,
        "data": {
            "term": plan["term"],
            "checkin_date": day,
            "message": "今天的节气小事已记下。",
            "disclaimer": plan["disclaimer"],
        },
    }


@router.get("/review", summary="这一节气我做到了什么")
async def review(request: Request, user_id: str = Depends(current_user)):
    plan = _plan_for(request, None, None)
    card = build_review_card(plan, _checkins(user_id, plan["term"]))
    return {"success": True, "data": card}


@router.get("/share-card", summary="节气回看家人分享卡片")
async def share_card(request: Request, user_id: str = Depends(current_user)):
    plan = _plan_for(request, None, None)
    card = build_review_card(plan, _checkins(user_id, plan["term"]))
    from app.services.share_poster import build_review_poster

    poster = build_review_poster(card)
    return {
        "success": True,
        "data": {
            "title": card["share_title"],
            "text": card["share_text"],
            "term": card["term"],
            "disclaimer": card["disclaimer"],
            "family_share_entry": card["family_share_entry"],
            "poster": poster,
        },
    }
