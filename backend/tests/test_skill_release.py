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


def test_acupoint_is_cultural_at_home_and_hidden_abroad():
    from app.skills.skill_release import public_record, visible_for_market

    meta = {
        "method": "摘录",
        "sources": ["公开页"],
        "version": "1",
        "category": "acupoint",
    }
    assert visible_for_market(meta, "cn")
    assert public_record(meta, "cn")["culture_note"] == "文化参考，不是诊疗"
    assert not visible_for_market(meta, "intl")
    assert not visible_for_market(meta, "global")
    plain = {**meta, "category": "sleep"}
    assert visible_for_market(plain, "intl")


def test_registry_keeps_sourced_acupoint_at_home_only():
    from app.skills.skill_registry import skill_registry

    rows = skill_registry.get_by_category("acupoint")
    assert rows
    skill = rows[0]
    old_sources, old_method = list(skill.sources), skill.method
    skill.sources = ["公开页"]
    skill.method = "摘录"
    try:
        assert skill not in skill_registry.released("intl")
        assert skill in skill_registry.released("cn")
    finally:
        skill.sources = old_sources
        skill.method = old_method
