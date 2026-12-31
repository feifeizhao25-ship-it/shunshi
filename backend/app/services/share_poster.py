"""分享海报数据：只挑选可公开给家人看的摘要，默认脱敏。

不返回睡眠、心情、精力明细，也不返回家人的饮食/作息/禁忌备注。
回看卡原有字段保持不变，海报字段由这里单独组装，方便与升级线 A 并行合并。
"""
from __future__ import annotations

from typing import Any

from app.services.seasons_plans import DISCLAIMER, POSITIONING

BRAND = "暖时禾"
AI_LABEL = "【本内容由 AI 生成】"
POSTER_NOTE = "海报默认脱敏，只展示节气与记录摘要，不含私密健康明细。"

# 家庭档案里存的是英文枚举；海报和国内界面只展示中文称呼。
FAMILY_RELATION_ZH = {
    "parent": "父母",
    "father": "父亲",
    "mother": "母亲",
    "spouse": "配偶",
    "husband": "丈夫",
    "wife": "妻子",
    "child": "子女",
    "son": "儿子",
    "daughter": "女儿",
    "elder": "长辈",
    "grandparent": "祖父母",
    "grandfather": "祖父",
    "grandmother": "祖母",
    "sibling": "兄弟姐妹",
    "brother": "兄弟",
    "sister": "姐妹",
    "friend": "亲友",
    "relative": "亲友",
    "other": "家人",
    "family": "家人",
}


def family_relation_zh(raw: object) -> str:
    text = str(raw or "").strip()
    if not text:
        return "家人"
    mapped = FAMILY_RELATION_ZH.get(text.lower())
    if mapped:
        return mapped
    if text.isascii() and text.replace("_", "").isalpha():
        return "家人"
    return text


def build_review_poster(card: dict[str, Any]) -> dict[str, Any]:
    term = str(card.get("term") or "")
    count = int(card.get("checkin_count") or 0)
    # P0 回看卡的 empty 还会看状态记录；海报只按真实打卡天数脱敏展示。
    checkin_empty = bool(card.get("checkin_empty")) if "checkin_empty" in card else count <= 0
    streak = int(card.get("streak_days") or 0)
    previous = card.get("previous_term") if isinstance(card.get("previous_term"), dict) else {}
    previous_name = str(previous.get("previous_term") or "")
    if checkin_empty:
        summary = f"这个{term}还没有节气打卡记录。海报只统计真正记下的日子，不会补写示例。"
        lines = ["打开暖时禾，记下今天的一件小事。"]
    else:
        summary = f"这个{term}，记下了 {count} 天。"
        lines = [f"真实打卡 {count} 天"]
        if streak > 0:
            lines.append(f"已连续记下 {streak} 天")
        if previous_name and card.get("can_compare_previous_term"):
            lines.append(f"已留下与上一节气「{previous_name}」的真实记录对照")
        elif previous_name:
            lines.append(f"上一节气「{previous_name}」的对照要等两边都有真实记录")
    share = (
        f"我在暖时禾记下了「{term}」的生活陪伴。"
        f"{summary}这是跟着节气过日子的自我管理记录，仅供家人看看近况。"
        f"{card.get('disclaimer') or DISCLAIMER}"
    )
    return {
        "kind": "solar_review",
        "brand": BRAND,
        "title": str(card.get("share_title") or f"{term}回看卡"),
        "term": term,
        "summary": summary,
        "lines": lines,
        "checkin_count": count,
        "empty": checkin_empty,
        "desensitized": True,
        "privacy_note": POSTER_NOTE,
        "positioning": POSITIONING,
        "disclaimer": str(card.get("disclaimer") or DISCLAIMER),
        "ai_generated": bool(card.get("ai_generated")),
        "ai_label": AI_LABEL if card.get("ai_generated") else "",
        "share_text": share,
        "illustration_key": term,
        "streak_days": streak if not checkin_empty else 0,
    }


def build_family_care_poster(care: dict[str, Any]) -> dict[str, Any]:
    term = str(care.get("term") or "")
    relation = family_relation_zh(care.get("relation"))
    # 只用关系称呼，不带姓名、年龄和档案备注。
    subtitle = f"给{relation}的日常关怀"
    summary = (
        f"{term}里的日常关怀摘要，只展示节气与作息安排，不含私密健康明细。"
        if term
        else "日常关怀摘要，只展示节气与作息安排，不含私密健康明细。"
    )
    lines = [
        f"{term}里，把作息和饭桌安排得从容一些。" if term else "把作息和饭桌安排得从容一些。",
        "具体饮食、作息和禁忌仍以这位家人自己的习惯为准。",
    ]
    share = (
        f"我在暖时禾记下了一份{term}节气关怀。"
        f"{subtitle}。这是跟着节气过日子的自我管理陪伴，仅供家人看看近况。"
        f"{DISCLAIMER}"
    )
    return {
        "kind": "family_care",
        "brand": BRAND,
        "title": f"{term}节气关怀",
        "term": term,
        "subtitle": subtitle,
        "summary": summary,
        "lines": lines,
        "desensitized": True,
        "privacy_note": POSTER_NOTE,
        "positioning": POSITIONING,
        "disclaimer": str(care.get("disclaimer") or DISCLAIMER),
        "ai_generated": bool(care.get("ai_generated")),
        "ai_label": AI_LABEL if care.get("ai_generated") else "",
        "share_text": share,
    }
