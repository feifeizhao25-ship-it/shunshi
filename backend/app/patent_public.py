"""公开的中成药条目不按体质推荐，也不给配伍结论。"""
from __future__ import annotations


def public_medicines(medicines: list[dict], constitution: str | None = None) -> dict:
    del constitution  # 体质不能用来筛选「适合」的药。
    items = []
    for med in medicines:
        info = str(med.get("general_info") or "")
        items.append({
            "id": med.get("id"),
            "name": med.get("name"),
            "general_info": info,
            "review_status": "待审核",
            "recommends": False,
        })
    return {
        "medicines": items,
        "total": len(items),
        "constitution_filter": None,
        "note": "不按体质推荐，也不提供配伍结论。",
    }


def public_interaction(name_a: str, name_b: str) -> dict:
    return {
        "has_interaction": None,
        "medicine_1": name_a,
        "medicine_2": name_b,
        "warning": "本服务不提供配伍结论，是否可同时使用请咨询医师或药师。",
        "review_status": "待审核",
    }
