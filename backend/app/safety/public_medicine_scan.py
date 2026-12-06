"""公开养生文案不得把中成药名和推荐、主治写在一起。

文化名录文件本身可以出现药名，不在这次扫描范围内。
"""
from __future__ import annotations

PATENT_MEDICINE_NAMES = (
    "六味地黄丸",
    "金匮肾气丸",
    "逍遥丸",
    "补中益气丸",
    "血府逐瘀丸",
    "二陈丸",
    "柏子养心丸",
    "板蓝根颗粒",
    "连花清瘟",
    "感冒灵",
    "藿香正气",
)

RECOMMEND_MARKS = ("推荐", "适合服用", "可以服用", "宜服", "主治")


def recommendation_hits(text: str) -> list[str]:
    """药名前后各 12 个字里出现推荐或主治，记一条。"""
    hits: list[str] = []
    for name in PATENT_MEDICINE_NAMES:
        start = 0
        while True:
            index = text.find(name, start)
            if index < 0:
                break
            window = text[max(0, index - 12) : index + len(name) + 12]
            if any(mark in window for mark in RECOMMEND_MARKS):
                hits.append(name)
            start = index + len(name)
    return hits
