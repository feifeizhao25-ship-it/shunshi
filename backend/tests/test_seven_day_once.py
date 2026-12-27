import sqlite3

from app.services.seven_day_once import claim_seven_day


def test_one_unionid_can_claim_the_seven_day_plan_only_once():
    conn = sqlite3.connect(":memory:")
    assert claim_seven_day(conn, "  union-1  ", "2026-12-07T03:00:00+00:00") == "claimed"
    assert claim_seven_day(conn, "union-1", "2026-12-08T03:00:00+00:00") == "already_claimed"
    assert claim_seven_day(conn, "", "2026-12-07T03:00:00+00:00") == "missing"
    assert claim_seven_day(conn, "union-2", "2026-12-07T03:00:00+00:00") == "claimed"
    rows = conn.execute("SELECT unionid FROM seven_day_claims ORDER BY unionid").fetchall()
    assert [row[0] for row in rows] == ["union-1", "union-2"]
