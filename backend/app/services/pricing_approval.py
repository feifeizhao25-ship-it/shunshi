"""Paid yearly prices stay draft until the owner explicitly approves them.

Unset, empty, or ``0`` keeps ¥399 / ¥888 as ``草稿，待主人定``: not on sale
and not available for purchase. Only ``1``, ``true``, ``yes``, or ``approved``
opens sale. Production compose does not set ``SHUNSHI_PRICING_OWNER_APPROVED``.
Refunds, restores, and reads of stored orders do not use this gate.
"""
from __future__ import annotations

import os
from collections.abc import Mapping

DRAFT_SALE_STATUS = "草稿，待主人定"
ON_SALE_STATUS = "在售"
DISCONTINUED_SALE_STATUS = "已停售"
FREE_SALE_STATUS = "免费"

_OPEN = {"1", "true", "yes", "approved"}
_DRAFT_PAID_PLANS = frozenset({"yangxin", "yiyang"})


def pricing_owner_approved(env: Mapping[str, str] | None = None) -> bool:
    source = os.environ if env is None else env
    raw = str(source.get("SHUNSHI_PRICING_OWNER_APPROVED") or "").strip().lower()
    return raw in _OPEN


def plan_sale_fields(plan_id: str, env: Mapping[str, str] | None = None) -> dict:
    """Public sale flags for a membership plan. Paid yearly prices default to draft."""
    if plan_id == "free":
        return {
            "on_sale": True,
            "available_for_purchase": False,
            "sale_status": FREE_SALE_STATUS,
        }
    if plan_id == "jiahe":
        return {
            "on_sale": False,
            "available_for_purchase": False,
            "sale_status": DISCONTINUED_SALE_STATUS,
        }
    if plan_id in _DRAFT_PAID_PLANS and pricing_owner_approved(env):
        return {
            "on_sale": True,
            "available_for_purchase": True,
            "sale_status": ON_SALE_STATUS,
        }
    return {
        "on_sale": False,
        "available_for_purchase": False,
        "sale_status": DRAFT_SALE_STATUS,
    }


def paid_plan_purchasable(plan_id: str, env: Mapping[str, str] | None = None) -> bool:
    """年付内容订阅 / 会员须主人审批。家和仍由商品 status 停售门禁处理，不走草稿审批。"""
    if plan_id in _DRAFT_PAID_PLANS:
        return pricing_owner_approved(env)
    if plan_id == "jiahe":
        return True
    return False


def draft_purchase_blocked_message() -> str:
    return "定价方案尚未获主人最终审批，暂不可购买"
