from datetime import datetime, timezone

from app.library.content_expiry import (
    beijing_today,
    classify_expiry,
    visible_items,
    weekly_expiry_report,
)


def test_beijing_date_rolls_after_utc_evening():
    # 2026-12-06 16:30 UTC 是北京时间 12 月 7 日 00:30。
    moment = datetime(2026, 12, 6, 16, 30, tzinfo=timezone.utc)
    assert beijing_today(moment).isoformat() == "2026-12-07"


def test_expired_items_drop_out_and_thirty_days_are_listed():
    today = beijing_today(datetime(2026, 12, 7, 1, 0, tzinfo=timezone.utc))
    items = [
        {"id": "old", "valid_until": "2026-12-06"},
        {"id": "soon", "valid_until": "2026-12-20"},
        {"id": "later", "valid_until": "2027-06-01"},
        {"id": "blank", "valid_until": ""},
    ]
    assert classify_expiry("2026-12-06", today) == "已失效"
    assert classify_expiry("2026-12-20", today) == "即将到期"
    assert classify_expiry("", today) == "未记录"
    visible = visible_items(items, today)
    assert [item["id"] for item in visible] == ["soon", "later", "blank"]
    assert visible[0]["expiry_state"] == "即将到期"
    report = weekly_expiry_report(items, today)
    assert [item["id"] for item in report["expired"]] == ["old"]
    assert [item["id"] for item in report["due_within_30_days"]] == ["soon"]
