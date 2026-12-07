"""月度小结。PDF、Word、CSV 都从同一批记录来。没有记录就写本月没有记录。"""
from __future__ import annotations

from app.services.report_export import build_csv, build_docx, build_pdf


def _rows(notes: list[dict]) -> list[dict]:
    if not notes:
        return [{"type": "月记", "content": "本月没有记录", "created_at": ""}]
    return [
        {
            "type": "月记",
            "content": item.get("note") or "",
            "created_at": item.get("date") or "",
        }
        for item in notes
    ]


def monthly_title(month: str) -> str:
    return f"顺时 · {month} 月度小结"


def build_monthly_csv(user_id: str, month: str, notes: list[dict]) -> bytes:
    return build_csv(user_id, _rows(notes), title=monthly_title(month), empty_text="本月没有记录")


def build_monthly_docx(user_id: str, month: str, notes: list[dict]) -> bytes:
    return build_docx(user_id, _rows(notes), title=monthly_title(month))


def build_monthly_pdf(user_id: str, month: str, notes: list[dict]) -> bytes:
    return build_pdf(user_id, _rows(notes), title=monthly_title(month))
