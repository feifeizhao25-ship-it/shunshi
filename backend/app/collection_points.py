"""五个采集点写入 ss_pool 和 ss_plan。企微没配齐就不外发。"""
from __future__ import annotations

import os
from datetime import datetime, timedelta, timezone

POINTS = ("signup", "profile", "checkin", "solar", "chat")
WINDOW = timedelta(minutes=5)
_WECOM_KEYS = ("WECOM_CORP_ID", "WECOM_AGENT_ID", "WECOM_APP_SECRET")


def ensure_tables(conn) -> None:
    conn.execute(
        """CREATE TABLE IF NOT EXISTS ss_pool (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            point TEXT NOT NULL,
            subject_key TEXT NOT NULL,
            recorded_at TEXT NOT NULL
        )"""
    )
    conn.execute(
        """CREATE TABLE IF NOT EXISTS ss_plan (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            pool_id INTEGER NOT NULL,
            point TEXT NOT NULL,
            subject_key TEXT NOT NULL,
            status TEXT NOT NULL,
            recorded_at TEXT NOT NULL
        )"""
    )


def record_point(conn, point: str, subject_key: str, recorded_at: str) -> str:
    if point not in POINTS:
        return "ignored"
    key = (subject_key or "").strip()
    if not key:
        return "missing"
    ensure_tables(conn)
    cursor = conn.execute(
        "INSERT INTO ss_pool (point, subject_key, recorded_at) VALUES (?, ?, ?)",
        (point, key, recorded_at),
    )
    conn.execute(
        "INSERT INTO ss_plan (pool_id, point, subject_key, status, recorded_at) VALUES (?, ?, ?, 'pending', ?)",
        (cursor.lastrowid, point, key, recorded_at),
    )
    return "recorded"


def wecom_configured(env: dict | None) -> bool:
    env = env or {}
    return all(str(env.get(name) or "").strip() for name in _WECOM_KEYS)


def subject_from_request(request) -> str:
    """从登录令牌取出用户标识。没有令牌或令牌无效时返回空串，不猜测。"""
    try:
        header = request.headers.get("authorization") or ""
    except Exception:
        return ""
    if not header.lower().startswith("bearer "):
        return ""
    try:
        from app.security import verify_token

        user_id = verify_token(request.app.state.settings, header[7:].strip())
        return str(user_id or "").strip()
    except Exception:
        return ""


def record_from_page(point: str, subject_key: str, conn=None, *, env=None, now: datetime | None = None) -> str:
    """注册、资料、打卡、节气、对话调用这里。

    只把用户标识写入本地表，不写手机号或正文。企微三项配置默认读环境变量，
    缺任何一项就不外发，也不把待发标成已发送。
    """
    key = (subject_key or "").strip()
    if point not in POINTS:
        return "ignored"
    if not key:
        return "missing"
    moment = now or datetime.now(timezone.utc)
    try:
        if conn is None:
            from app.database.db import get_db

            conn = get_db()
        status = record_point(conn, point, key, moment.isoformat())
        if status != "recorded":
            return status
        conn.commit()
    except Exception:
        return "unavailable"
    # 配置留空时不外发。即便三项都写了，页面路径也不调用真正的发送，待发保持 pending。
    try:
        deliver_pending(conn, moment, os.environ if env is None else env, _do_not_send)
        conn.commit()
    except Exception:
        pass
    return "recorded"


def _do_not_send(_row_id: int) -> None:
    raise RuntimeError("wecom_not_sent")


def deliver_pending(conn, now: datetime, env: dict | None, send) -> str:
    """五分钟内且三项企微配置都在才外发。缺配置时不调用 send。"""
    if not wecom_configured(env):
        return "not_configured"
    ensure_tables(conn)
    rows = conn.execute(
        "SELECT id, recorded_at FROM ss_plan WHERE status = 'pending'"
    ).fetchall()
    sent = 0
    for row in rows:
        recorded = datetime.fromisoformat(row[1])
        if now - recorded > WINDOW:
            conn.execute("UPDATE ss_plan SET status = 'late' WHERE id = ?", (row[0],))
            continue
        send(row[0])
        conn.execute("UPDATE ss_plan SET status = 'sent' WHERE id = ?", (row[0],))
        sent += 1
    return "sent" if sent else "none"
