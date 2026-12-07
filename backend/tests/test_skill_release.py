from datetime import date

from app.skills.skill_release import can_release, release_record


def test_missing_source_method_or_version_stays_offline():
    base = {"method": "摘录", "sources": ["公开页"], "version": "1"}
    assert can_release(base, today=date(2026, 12, 7))
    assert not can_release({**base, "sources": []})
    assert not can_release({**base, "method": "  "})
    assert not can_release({**base, "version": ""})


def test_past_valid_until_stays_offline_and_blank_reviewer_is_omitted():
    meta = {
        "method": "摘录",
        "sources": ["公开页"],
        "version": "1",
        "valid_until": "2020-01-01",
        "reviewer": "  ",
    }
    assert not can_release(meta, today=date(2026, 12, 7))
    record = release_record({**meta, "valid_until": "2099-01-01"})
    assert "reviewer" not in record
