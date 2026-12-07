"""药食同源目录。只整理仓库里已经这么称呼的食材，不新写主治。"""
from __future__ import annotations

CATALOG = (
    {
        "name": "枸杞",
        "note": "已有本草条目称它为药食同源食材",
        "source": "顺时本草条目",
        "method": "从已有条目整理",
        "version": "未记录",
        "review_status": "待审核",
    },
    {
        "name": "山药",
        "note": "已有食谱条目称它为药食同源食材",
        "source": "顺时食谱条目",
        "method": "从已有条目整理",
        "version": "未记录",
        "review_status": "待审核",
    },
    {
        "name": "薏米",
        "note": "已有食谱条目称它为药食同源食材",
        "source": "顺时食谱条目",
        "method": "从已有条目整理",
        "version": "未记录",
        "review_status": "待审核",
    },
)

SKILL_SOURCES = {
    "constitution_medicine_food": {
        "source": "顺时药食同源目录",
        "method": "从已有条目整理",
        "version": "未记录",
        "review_status": "待审核",
    },
    "detect_food_conflict": {
        "source": "顺时食物相克接口",
        "method": "只保留已有条目，不写相克结论",
        "version": "未记录",
        "review_status": "待审核",
    },
}


def public_catalog() -> list[dict]:
    published = []
    for item in CATALOG:
        if not (item["source"] and item["method"] and item["version"]):
            continue
        if "主治" in item["note"] or item["review_status"] != "待审核":
            continue
        published.append(dict(item))
    return published


def herb_for_audience(herb: dict, *, breastfeeding: bool) -> dict | None:
    from app.safety.contraindications import names_for

    hidden = names_for(frozenset({"breastfeeding"})) if breastfeeding else ()
    if any(name in str(herb.get("name_cn") or "") for name in hidden):
        return None
    shown = dict(herb)
    if hidden:
        shown["common_pairs"] = [
            pair for pair in herb.get("common_pairs", [])
            if not any(name in pair for name in hidden)
        ]
    return shown


def skill_source(skill_id: str) -> dict | None:
    record = SKILL_SOURCES.get(skill_id)
    if not record:
        return None
    if not (record["source"] and record["method"] and record["version"]):
        return None
    if record["review_status"] in ("已审核", "已核验"):
        return None
    return dict(record)


def public_conflict(pair: dict) -> dict:
    """传统搭配只保留名字。不写相克、结石或等待小时数。"""
    shown = dict(pair)
    shown["reason"] = "这是传统说法，不作为饮食结论。"
    shown["tcm_view"] = "不作为搭配禁忌或中毒结论。待审核。"
    shown["recommended_interval_hours"] = None
    shown["review_status"] = "待审核"
    return shown
