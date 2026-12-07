import sqlite3
from datetime import datetime, timedelta

from app.collection_points import POINTS, deliver_pending, record_point

NOW = datetime(2026, 12, 7, 3, 0, 0)
STAMP = NOW.isoformat()


def test_five_points_write_pool_and_plan():
    conn = sqlite3.connect(":memory:")
    assert record_point(conn, "unknown", "user-1", STAMP) == "ignored"
    assert record_point(conn, "signup", "  ", STAMP) == "missing"
    for point in POINTS:
        assert record_point(conn, point, "user-1", STAMP) == "recorded"
    pool = conn.execute("SELECT point FROM ss_pool ORDER BY id").fetchall()
    plan = conn.execute("SELECT point, status FROM ss_plan ORDER BY id").fetchall()
    assert [row[0] for row in pool] == list(POINTS)
    assert [row[0] for row in plan] == list(POINTS)
    assert {row[1] for row in plan} == {"pending"}


def test_wecom_stays_quiet_until_configured_and_inside_five_minutes():
    conn = sqlite3.connect(":memory:")
    record_point(conn, "signup", "user-1", STAMP)
    sent = []
    assert deliver_pending(conn, NOW, {}, lambda row_id: sent.append(row_id)) == "not_configured"
    assert sent == []
    assert conn.execute("SELECT status FROM ss_plan").fetchone()[0] == "pending"

    ready = {"WECOM_CORP_ID": "corp", "WECOM_AGENT_ID": "1", "WECOM_APP_SECRET": "secret"}
    assert deliver_pending(conn, NOW + timedelta(minutes=5), ready, lambda row_id: sent.append(row_id)) == "sent"
    assert sent == [1]
    assert conn.execute("SELECT status FROM ss_plan").fetchone()[0] == "sent"

    late_at = (NOW - timedelta(minutes=6)).isoformat()
    record_point(conn, "chat", "user-1", late_at)
    assert deliver_pending(conn, NOW, ready, lambda row_id: sent.append(row_id)) == "none"
    assert sent == [1]
    statuses = [row[0] for row in conn.execute("SELECT status FROM ss_plan ORDER BY id")]
    assert statuses == ["sent", "late"]
