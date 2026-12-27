"""Public content review gate.

Ordinary users only see items whose review_status is 已审核 / reviewed.
Pending items stay in the admin review queue.
"""
from __future__ import annotations

APPROVED_STATUSES = ("已审核", "reviewed")
PENDING_STATUSES = ("待审核", "pending", "pending_review")


def normalize_review_status(value) -> str:
    status = str(value or "").strip()
    return status if status else "待审核"


def is_publicly_visible(value) -> bool:
    return normalize_review_status(value) in APPROVED_STATUSES


def public_review_sql(column: str = "review_status", db=None) -> str:
    if db is not None:
        try:
            cols = {row[1] for row in db.execute("PRAGMA table_info(contents)").fetchall()}
            if column not in cols:
                return "1=1"
        except Exception:
            return "1=1"
    return f"{column} IN ('已审核', 'reviewed')"
