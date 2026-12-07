from app.constitution_culture import cultural_constitution_note, public_constitution


def test_domestic_constitution_result_is_cultural_and_unreviewed():
    view = public_constitution(False)
    assert view["framing"] == "文化参考"
    assert view["review_status"] == "待审核"
    assert view["is_diagnosis"] is False
    note = view["note"]
    assert note == cultural_constitution_note(False)
    assert "不是诊疗" in note
    assert "黄芪" not in note
    assert "已核验" not in note
    assert "已审核" not in note


def test_international_constitution_result_stays_in_english():
    note = cultural_constitution_note(True)
    assert "Pending review" in note
    assert "Not a diagnosis" in note
    lowered = note.lower()
    for banned in ("meridian", "detox", "immunity"):
        assert banned not in lowered
    assert not any("\u4e00" <= char <= "\u9fff" for char in note)
