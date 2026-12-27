from datetime import datetime

from app.reminders import in_app_reminders, in_quiet_hours

NOON = datetime(2026, 12, 7, 12, 0)


def test_reminders_stay_in_the_app_and_match_the_language():
    zh = in_app_reminders(lang="zh", now=NOON, push_provider="")
    assert zh["pushed"] is False
    assert zh["push_provider"] == ""
    assert [item["title"] for item in zh["items"]] == ["早间提醒", "午间提醒", "晚间提醒"]
    assert all(item["review_status"] == "待审核" for item in zh["items"])

    en = in_app_reminders(lang="en", now=NOON, push_provider="fcm")
    assert en["pushed"] is False
    assert [item["title"] for item in en["items"]] == ["Morning reminder", "Midday reminder", "Evening reminder"]
    assert all(item["review_status"] == "Pending review" for item in en["items"])
    assert not any("\u4e00" <= char <= "\u9fff" for item in en["items"] for char in item["title"])


def test_quiet_hours_and_a_disabled_slot_drop_reminders():
    quiet = {"enabled": True, "start_time": "22:00", "end_time": "08:00"}
    assert in_quiet_hours(quiet, datetime(2026, 12, 7, 23, 0)) is True
    assert in_quiet_hours(quiet, NOON) is False
    assert in_app_reminders(lang="zh", quiet=quiet, now=datetime(2026, 12, 7, 23, 30))["items"] == []
    kept = in_app_reminders(lang="zh", preferences={"noon": False}, now=NOON)
    assert [item["slot"] for item in kept["items"]] == ["morning", "evening"]
