"""节气连续陪伴：七日小计划、每日打卡、节气回看卡与年度节气回顾。"""
from __future__ import annotations

import json
import uuid
from datetime import date
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from pydantic import BaseModel, Field, field_validator

from app.database.db import get_db
from app.deps import current_user
from app.router.solar_terms import _resolve_audience, _test_clock_day, get_current_solar_term
from app.services.seasons_plans import (
    ACTION_LABELS,
    DISCLAIMER,
    POSITIONING,
    build_review_card,
    generate_seven_day_plan,
    parse_completed_items,
)
from app.services.solar_archive import load_archive
from app.services.solar_status import compare_status, load_status_records
from app.utils import solar_term_calendar

router = APIRouter(prefix="/api/v1/solar-companion", tags=["节气陪伴"])

ALLOWED_ACTIONS = set(ACTION_LABELS)


class CheckinRequest(BaseModel):
    plan_date: Optional[str] = Field(None, description="打卡日期，默认今天")
    note: Optional[str] = Field(None, max_length=200)
    completed_items: Optional[list[str]] = Field(None, description="今天做到的小事：rest/diet/movement/mood")
    feeling: Optional[str] = Field(None, max_length=200, description="可选感受")

    @field_validator("completed_items")
    @classmethod
    def validate_items(cls, value):
        if value is None:
            return value
        return [str(item).strip() for item in value if str(item).strip()]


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
    columns = {row[1] for row in db.execute("PRAGMA table_info(solar_companion_checkins)").fetchall()}
    if "completed_items" not in columns:
        db.execute("ALTER TABLE solar_companion_checkins ADD COLUMN completed_items TEXT DEFAULT '[]'")
    if "feeling" not in columns:
        db.execute("ALTER TABLE solar_companion_checkins ADD COLUMN feeling TEXT DEFAULT ''")
    db.commit()


_ensure_tables()


def _archive_for(request: Request, user_id: str | None, constitution: Optional[str], life_stage: Optional[str]) -> dict:
    archive = load_archive(request, user_id)
    if constitution:
        archive["constitution"] = constitution
    if life_stage:
        archive["life_stage"] = life_stage
    if not archive.get("constitution") or not archive.get("life_stage"):
        cons, stage = _resolve_audience(request, constitution, life_stage)
        archive["constitution"] = archive.get("constitution") or cons
        archive["life_stage"] = archive.get("life_stage") or stage
    return archive


def _plan_for(
    request: Request,
    constitution: Optional[str],
    life_stage: Optional[str],
    user_id: str | None = None,
) -> dict:
    day = _today(request)
    term = get_current_solar_term(day)
    archive = _archive_for(request, user_id, constitution, life_stage)
    return generate_seven_day_plan(
        term,
        day=day,
        constitution=archive.get("constitution") or constitution,
        life_stage=archive.get("life_stage") or life_stage,
        archive=archive,
    )


def _checkins(user_id: str, term_name: str) -> list[dict]:
    db = get_db()
    rows = db.execute(
        """SELECT id, user_id, term_name, checkin_date, note, created_at,
                  COALESCE(completed_items, '[]') AS completed_items,
                  COALESCE(feeling, '') AS feeling
           FROM solar_companion_checkins
           WHERE user_id = ? AND term_name = ?
           ORDER BY checkin_date ASC""",
        (user_id, term_name),
    ).fetchall()
    out = []
    for row in rows:
        item = dict(row)
        item["completed_items"] = parse_completed_items(item.get("completed_items"))
        out.append(item)
    return out


def _all_checkins(user_id: str) -> list[dict]:
    db = get_db()
    rows = db.execute(
        """SELECT id, user_id, term_name, checkin_date, note, created_at,
                  COALESCE(completed_items, '[]') AS completed_items,
                  COALESCE(feeling, '') AS feeling
           FROM solar_companion_checkins
           WHERE user_id = ?
           ORDER BY checkin_date ASC""",
        (user_id,),
    ).fetchall()
    out = []
    for row in rows:
        item = dict(row)
        item["completed_items"] = parse_completed_items(item.get("completed_items"))
        out.append(item)
    return out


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


def _status_for_window(user_id: str, window: dict) -> dict:
    start = str(window.get("start") or "")
    end = str(window.get("end") or "")
    records = load_status_records(user_id, start, end) if start and end else []
    return compare_status(records, start=start or "1970-01-01", end=end or "1970-01-01")


def _review_for(request: Request, user_id: str) -> dict:
    plan = _plan_for(request, None, None, user_id=user_id)
    status = _status_for_window(user_id, plan.get("window") or {})
    return build_review_card(plan, _checkins(user_id, plan["term"]), status=status)


@router.get("/plan", summary="当前节气七日小计划")
async def get_plan(
    request: Request,
    constitution: Optional[str] = Query(None),
    life_stage: Optional[str] = Query(None),
):
    user_id = _maybe_user(request)
    plan = _plan_for(request, constitution, life_stage, user_id=user_id)
    checked = []
    today_items: list[str] = []
    if user_id:
        rows = _checkins(user_id, plan["term"])
        checked = [row["checkin_date"] for row in rows]
        for row in rows:
            if row["checkin_date"] == plan["today"]:
                today_items = row.get("completed_items") or []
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
            "today_completed_items": today_items,
            "checkin_label": "今日已打卡" if today in checked else "记下今天做到的事",
        },
    }


@router.post("/checkin", summary="节气小计划打卡，可记下今天做到的小事")
async def checkin(
    request: Request,
    body: CheckinRequest,
    user_id: str = Depends(current_user),
):
    plan = _plan_for(request, None, None, user_id=user_id)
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
        if day > plan["today"]:
            raise HTTPException(status_code=400, detail="还没到这一天，不能提前打卡")
    raw_items = body.completed_items or []
    unknown = [item for item in raw_items if item not in ALLOWED_ACTIONS]
    if unknown:
        raise HTTPException(status_code=400, detail="完成项只能是作息、饮食、动作或心情")
    items = parse_completed_items(raw_items)
    feeling = (body.feeling or body.note or "").strip()
    db = get_db()
    checkin_id = uuid.uuid4().hex
    try:
        db.execute(
            """INSERT INTO solar_companion_checkins
               (id, user_id, term_name, checkin_date, note, completed_items, feeling)
               VALUES (?, ?, ?, ?, ?, ?, ?)
               ON CONFLICT(user_id, term_name, checkin_date) DO UPDATE SET
                 note = excluded.note,
                 completed_items = excluded.completed_items,
                 feeling = excluded.feeling""",
            (
                checkin_id,
                user_id,
                plan["term"],
                day,
                (body.note or "").strip(),
                json.dumps(items, ensure_ascii=False),
                feeling,
            ),
        )
        db.commit()
    except Exception as exc:
        db.rollback()
        raise HTTPException(status_code=500, detail="打卡没有保存成功，请稍后重试") from exc
    labels = [ACTION_LABELS[key] for key in items]
    if labels:
        message = "今天做到了：" + "、".join(labels) + "。已经记下。"
    else:
        message = "今天的节气小事已记下。"
    return {
        "success": True,
        "data": {
            "term": plan["term"],
            "checkin_date": day,
            "completed_items": items,
            "completed_labels": labels,
            "feeling": feeling,
            "message": message,
            "disclaimer": plan["disclaimer"],
        },
    }


@router.get("/review", summary="这一节气我做到了什么")
async def review(request: Request, user_id: str = Depends(current_user)):
    return {"success": True, "data": _review_for(request, user_id)}


@router.get("/share-card", summary="节气回看家人分享卡片")
async def share_card(request: Request, user_id: str = Depends(current_user)):
    card = _review_for(request, user_id)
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


@router.get("/annual-review", summary="年度节气回顾")
async def annual_review(
    request: Request,
    year: Optional[int] = Query(None, ge=2000, le=2100),
    user_id: str = Depends(current_user),
):
    today = _today(request)
    target_year = year or today.year
    checkins = _all_checkins(user_id)
    year_checkins = [row for row in checkins if str(row.get("checkin_date") or "").startswith(str(target_year))]
    status_records = load_status_records(user_id, f"{target_year}-01-01", f"{target_year}-12-31")
    grouped: dict[str, dict] = {}
    for row in year_checkins:
        day = str(row.get("checkin_date") or "")
        name = str(row.get("term_name") or solar_term_calendar.term_on(date.fromisoformat(day)))
        bucket = grouped.setdefault(name, {"checkins": [], "status": []})
        bucket["checkins"].append(row)
    for row in status_records:
        name = solar_term_calendar.term_on(date.fromisoformat(row["date"]))
        bucket = grouped.setdefault(name, {"checkins": [], "status": []})
        bucket["status"].append(row)
    walked = []
    for name in solar_term_calendar.TERM_NAMES:
        bucket = grouped.get(name)
        if not bucket:
            continue
        term_checkins = bucket["checkins"]
        term_status = bucket["status"]
        labels = []
        for row in term_checkins:
            for key in row.get("completed_items") or []:
                label = ACTION_LABELS.get(key)
                if label and label not in labels:
                    labels.append(label)
        dates = [str(row.get("checkin_date")) for row in term_checkins] + [row["date"] for row in term_status]
        start = min(dates) if dates else ""
        end = max(dates) if dates else ""
        status = compare_status(term_status, start=start or f"{target_year}-01-01", end=end or f"{target_year}-12-31")
        walked.append({
            "term": name,
            "start": start,
            "end": end,
            "checkin_count": len(term_checkins),
            "completed_labels": labels,
            "status_recorded_days": status.get("recorded_days") or 0,
            "status_empty": bool(status.get("empty")),
            "status_summary": (
                status["comparison"]["summary"]
                if status.get("can_compare") and status.get("comparison")
                else (status.get("need_more_message") or status.get("empty_message") or "")
            ),
        })
    empty = not year_checkins and not status_records
    if empty:
        summary = (
            f"{target_year} 年还没有节气打卡或状态记录。"
            "年度回顾只汇总你真正记下的内容，不会补写示例，也不会画出示例曲线。"
        )
    else:
        summary = (
            f"{target_year} 年，你走过了 {len(walked)} 个有记录的节气，"
            f"记下了 {len(year_checkins)} 次节气小事"
            + (f"，并留下了 {len(status_records)} 天状态记录。" if status_records else "。")
            + "下面只展示你自己的记录。"
        )
    speak = f"{target_year}年节气回顾。{summary}{DISCLAIMER}"
    return {
        "success": True,
        "data": {
            "title": f"{target_year}年节气回顾",
            "year": target_year,
            "empty": empty,
            "empty_title": "还没有可回顾的节气记录" if empty else "",
            "empty_message": summary if empty else "",
            "summary": summary,
            "terms": walked,
            "term_count": len(walked),
            "checkin_count": len(year_checkins),
            "status_recorded_days": len(status_records),
            "status_empty": not status_records,
            "status_empty_message": (
                "这一年还没有睡眠、心情或精力记录。没有记录时不展示示例分数。"
                if not status_records else ""
            ),
            "speak_text": speak,
            "voice_entry": "播报年度节气回顾",
            "positioning": POSITIONING,
            "disclaimer": DISCLAIMER,
            "ai_generated": False,
            "source": "回顾只汇总你自己的节气打卡、日记和每日状态记录。",
        },
    }
