"""家人节气关怀文案不得叠出「饮食：饮食：」或「作息：第1天作息：」。"""
from datetime import date

from app.services.family_care import build_member_seasonal_care, strip_care_prefixes


def test_strip_care_prefixes_removes_repeated_labels():
    assert strip_care_prefixes("饮食：饮食：可以准备家常应季饭菜。") == "可以准备家常应季饭菜。"
    assert strip_care_prefixes("作息：第1天作息：晚上按时休息。") == "晚上按时休息。"
    assert strip_care_prefixes("第1天作息：晚上按时休息。") == "晚上按时休息。"
    assert strip_care_prefixes("饮食:清淡") == "清淡"
    assert strip_care_prefixes("晚饭清淡") == "晚饭清淡"


def test_member_seasonal_care_lines_have_single_prefix():
    care = build_member_seasonal_care(
        {"id": "m1", "member_name": "家人甲", "relation": "parent", "health_data": {}},
        day=date(2026, 12, 23),
    )
    assert care["diet"].startswith("饮食：")
    assert care["rest"].startswith("作息：")
    assert care["taboo"].startswith("禁忌：")
    assert "饮食：饮食：" not in care["diet"]
    assert "作息：作息：" not in care["rest"]
    assert "作息：第" not in care["rest"]
    assert "第1天作息：" not in care["rest"]
    assert care["diet"].count("饮食：") == 1
    assert care["rest"].count("作息：") == 1
    blob = care["diet"] + care["rest"] + care["speak_text"]
    assert "饮食：饮食：" not in blob
    assert "作息：第1天作息：" not in blob


def test_member_notes_keep_single_prefix_when_notes_already_labeled():
    care = build_member_seasonal_care(
        {
            "id": "m2",
            "member_name": "家人乙",
            "health_data": {
                "diet_notes": "饮食：晚饭清淡",
                "rest_notes": "作息：晚上十点前休息",
                "taboo_notes": "禁忌：不吃香菜",
            },
        },
        day=date(2026, 12, 23),
    )
    assert care["diet"] == "饮食：晚饭清淡"
    assert care["rest"] == "作息：晚上十点前休息"
    assert care["taboo"] == "禁忌：不吃香菜"
