from datetime import datetime, timedelta, timezone

from app.services.content_report import open_report, overdue


def test_a_card_report_is_due_in_24_hours_and_stays_open():
    book = {}
    opened = datetime(2026, 12, 7, 3, 0, tzinfo=timezone.utc)
    first = open_report("card-1", opened, book)
    assert first["opened"] is True
    assert first["status"] == "待处理"
    assert first["due_at"] == opened + timedelta(hours=24)
    again = open_report("card-1", opened + timedelta(hours=3), book)
    assert again["opened"] is False
    assert again["due_at"] == first["due_at"]
    assert overdue(book, opened + timedelta(hours=23)) == []
    assert overdue(book, opened + timedelta(hours=24)) == ["card-1"]
