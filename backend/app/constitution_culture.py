"""体质结果对外只作文化参考。不写价格，不写审核人，不标已核验。"""
from __future__ import annotations

NOTE_ZH = "这是生活习惯倾向的文化参考，待审核，不是诊疗。"
NOTE_EN = "A lifestyle tendency for cultural context. Pending review. Not a diagnosis."


def cultural_constitution_note(english: bool = False) -> str:
    return NOTE_EN if english else NOTE_ZH


def public_constitution(english: bool = False) -> dict:
    if english:
        return {
            "framing": "Cultural context",
            "review_status": "Pending review",
            "is_diagnosis": False,
            "note": NOTE_EN,
        }
    return {
        "framing": "文化参考",
        "review_status": "待审核",
        "is_diagnosis": False,
        "note": NOTE_ZH,
    }
