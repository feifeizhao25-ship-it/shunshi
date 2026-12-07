import ast
import sqlite3
from datetime import datetime, timedelta
from pathlib import Path

from app.collection_points import POINTS, deliver_pending, record_from_page, record_point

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


PAGE_CALLS = {
    "app/router/auth.py": "signup",
    "app/routers/user.py": "profile",
    "app/router/journal.py": "checkin",
    "app/router/solar_terms.py": "solar",
    "app/routers/chat.py": "chat",
}


def _called_points(path: Path) -> set[str]:
    tree = ast.parse(path.read_text(encoding="utf-8"))
    found = set()
    for node in ast.walk(tree):
        if not isinstance(node, ast.Call):
            continue
        func = node.func
        name = func.id if isinstance(func, ast.Name) else getattr(func, "attr", "")
        if name != "record_from_page" or not node.args:
            continue
        arg = node.args[0]
        if isinstance(arg, ast.Constant) and isinstance(arg.value, str):
            found.add(arg.value)
    return found


def test_five_pages_call_the_collector():
    backend = Path(__file__).resolve().parents[1]
    for relative, point in PAGE_CALLS.items():
        assert point in _called_points(backend / relative)


def test_page_recording_stays_local_when_wecom_is_empty_or_filled():
    conn = sqlite3.connect(":memory:")
    filled = {"WECOM_CORP_ID": "corp", "WECOM_AGENT_ID": "1", "WECOM_APP_SECRET": "secret"}
    for point in POINTS:
        assert record_from_page(point, "user-1", conn, env={}, now=NOW) == "recorded"
        assert record_from_page(point, "user-1", conn, env=filled, now=NOW) == "recorded"
    statuses = [row[0] for row in conn.execute("SELECT status FROM ss_plan")]
    assert statuses
    assert set(statuses) == {"pending"}
    assert record_from_page("signup", "", conn, env={}) == "missing"
