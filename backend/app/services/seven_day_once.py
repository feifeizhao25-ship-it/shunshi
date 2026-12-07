"""七天计划按 unionid 只记一次。不写价格，也不发放会员权益。"""
from __future__ import annotations


def claim_seven_day(conn, unionid: str, claimed_at: str) -> str:
    key = (unionid or "").strip()
    if not key:
        return "missing"
    conn.execute(
        """CREATE TABLE IF NOT EXISTS seven_day_claims (
            unionid TEXT PRIMARY KEY,
            claimed_at TEXT NOT NULL
        )"""
    )
    row = conn.execute("SELECT unionid FROM seven_day_claims WHERE unionid = ?", (key,)).fetchone()
    if row:
        return "already_claimed"
    conn.execute(
        "INSERT INTO seven_day_claims (unionid, claimed_at) VALUES (?, ?)",
        (key, claimed_at),
    )
    return "claimed"
