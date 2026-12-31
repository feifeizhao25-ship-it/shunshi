"""拍照识食材之后的当季节气搭配。

只用已识别出的食材名、当前节气和用户档案做生活化搭配，不再调用模型。
孕期、哺乳期与慢病人群沿用现有禁忌过滤。
"""
from __future__ import annotations

from datetime import date
from typing import Any

from app.router.recipe import RECIPES
from app.safety.contraindications import filter_text, flags_from_profile, names_for
from app.services.solar_audience import filter_solar_term
from app.utils import solar_term_calendar

DISCLAIMER = "搭配建议只作日常饮食参考，不构成医疗诊断。"
SOURCE_NOTE = "搭配来自暖时禾节气生活资料与现有食谱条目，待审核。"
CARD_TITLE = "当季节气搭配"


def _blocked_names(life_stage: str | None, health_concerns: list[str] | None) -> tuple[str, ...]:
    flags = flags_from_profile(life_stage=life_stage, health_concerns=health_concerns)
    names = list(names_for(flags))
    stage = str(life_stage or "")
    if any(token in stage for token in ("慢性", "服药", "用药")):
        names.extend(["当归", "黄芪", "附子"])
    return tuple(sorted(set(names), key=len, reverse=True))


def _contains_blocked(text: str, blocked: tuple[str, ...]) -> bool:
    return any(name and name in text for name in blocked)


def _recipe_allowed(recipe: dict, blocked: tuple[str, ...]) -> bool:
    blob = " ".join(
        [
            str(recipe.get("name") or ""),
            " ".join(str(item.get("name") or "") for item in recipe.get("ingredients") or []),
        ]
    )
    return not _contains_blocked(blob, blocked)


def _season_key(term_name: str) -> str:
    season = solar_term_calendar.season_of(term_name)
    return {"春": "spring", "夏": "summer", "秋": "autumn", "冬": "winter"}[season]


def build_seasonal_pairing(
    ingredient_name: str,
    *,
    day: date | None = None,
    constitution: str | None = None,
    life_stage: str | None = None,
    health_concerns: list[str] | None = None,
    term: dict | None = None,
) -> dict[str, Any]:
    day = day or solar_term_calendar.beijing_today()
    term_name = solar_term_calendar.term_on(day)
    if term is None:
        from app.router.solar_terms import get_solar_term_by_name

        term = get_solar_term_by_name(term_name) or {"name": term_name, "foods": [], "suggestions": []}
    filtered = filter_solar_term(dict(term), constitution=constitution, life_stage=life_stage)
    blocked = _blocked_names(life_stage, health_concerns)
    flags = flags_from_profile(life_stage=life_stage, health_concerns=health_concerns)

    seasonal_foods = [
        str(item) for item in (filtered.get("foods") or [])
        if str(item).strip() and not _contains_blocked(str(item), blocked)
    ]
    alternatives = [item for item in seasonal_foods if item != ingredient_name][:3]
    if not alternatives:
        alternatives = ["山药", "白菜", "豆腐"]
        alternatives = [item for item in alternatives if not _contains_blocked(item, blocked)][:3]

    season = _season_key(filtered.get("name") or term_name)
    recipe = None
    for item in RECIPES:
        seasons = item.get("seasons") or []
        if season not in seasons and "all" not in seasons:
            continue
        if not _recipe_allowed(item, blocked):
            continue
        names = [str(ing.get("name") or "") for ing in item.get("ingredients") or []]
        if ingredient_name and any(ingredient_name in name or name in ingredient_name for name in names):
            recipe = item
            break
        if recipe is None:
            recipe = item

    pairing_foods = [ingredient_name] if ingredient_name else []
    pairing_foods.extend(alternatives[:2])
    pairing_line = "、".join(dict.fromkeys([x for x in pairing_foods if x]))
    advice = (
        f"现在是{filtered.get('name') or term_name}。"
        f"可以把「{ingredient_name or '手头的食材'}」和当季常见的{('、'.join(alternatives) if alternatives else '家常菜')}放在同一餐里，按自己的饭量安排。"
    )
    advice = filter_text(advice, flags)
    notes = list(filtered.get("audience_notes") or [])
    stage = str(life_stage or "")
    if any(token in stage for token in ("慢性", "服药", "用药")):
        notes.append("正在按医嘱用药或有长期健康问题时，饮食调整请先问负责的医生。这里不提供用药建议。")

    recipe_card = None
    if recipe is not None:
        recipe_card = {
            "id": recipe["id"],
            "name": recipe["name"],
            "path": f"/recipe-detail/{recipe['id']}",
            "summary": f"可查看节气食谱「{recipe['name']}」的家常做法。",
        }

    return {
        "title": CARD_TITLE,
        "term": filtered.get("name") or term_name,
        "ingredient": ingredient_name,
        "pairing": pairing_line,
        "advice": advice,
        "alternatives": alternatives,
        "recipe": recipe_card,
        "audience_notes": notes,
        "disclaimer": DISCLAIMER,
        "source": SOURCE_NOTE,
        "review_status": "待审核",
        "ai_generated": False,
    }
