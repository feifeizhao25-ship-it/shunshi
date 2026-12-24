"""识图结果之后的节气搭配入口。

视觉识别仍走现有食材扫描链路（日成本上限、内容审核失败即拒绝）。
本模块只接收已经通过审核的识别结果，生成当季节气搭配，不再次调用模型。
"""
from __future__ import annotations

from datetime import date
from typing import Any

from app.services.seasonal_ingredient_pairing import build_seasonal_pairing


def pairing_after_recognition(
    ingredient_name: str,
    *,
    day: date | None = None,
    constitution: str | None = None,
    life_stage: str | None = None,
    health_concerns: list[str] | None = None,
) -> dict[str, Any]:
    return build_seasonal_pairing(
        ingredient_name,
        day=day,
        constitution=constitution,
        life_stage=life_stage,
        health_concerns=health_concerns,
    )
