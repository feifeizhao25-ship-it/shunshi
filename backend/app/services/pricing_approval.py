"""Domestic membership prices approved by the owner on 2026-12-27.

养心版 ¥28/月 · ¥280/年，颐养版 ¥68/月 · ¥680/年，家和版 ¥128/月 · ¥1280/年。
Monthly and yearly SKUs may be displayed and validated against this catalogue.

``SHUNSHI_PRICING_OWNER_APPROVED`` remains a kill switch: ``0``, ``false``,
``no``, or ``draft`` closes paid sale. Unset keeps the recorded approval.
Payment-channel switches, sandbox mode, and merchant credentials are separate
and still fail closed. Refunds, restores, and reads of stored orders do not
use this gate.
"""
from __future__ import annotations

import os
from collections.abc import Mapping

DRAFT_SALE_STATUS = "草稿，待主人定"
ON_SALE_STATUS = "在售"
DISCONTINUED_SALE_STATUS = "已停售"
FREE_SALE_STATUS = "免费"
OWNER_APPROVED_ON = "2026-12-27"

_OPEN = {"1", "true", "yes", "approved"}
_CLOSED = {"0", "false", "no", "draft"}
_PAID_PLANS = frozenset({"yangxin", "yiyang", "jiahe"})


def pricing_owner_approved(env: Mapping[str, str] | None = None) -> bool:
    source = os.environ if env is None else env
    raw = str(source.get("SHUNSHI_PRICING_OWNER_APPROVED") or "").strip().lower()
    if raw in _CLOSED:
        return False
    if raw in _OPEN:
        return True
    return True


def plan_sale_fields(plan_id: str, env: Mapping[str, str] | None = None) -> dict:
    """Public sale flags for a membership plan."""
    if plan_id == "free":
        return {
            "on_sale": True,
            "available_for_purchase": False,
            "sale_status": FREE_SALE_STATUS,
        }
    if plan_id in _PAID_PLANS and pricing_owner_approved(env):
        return {
            "on_sale": True,
            "available_for_purchase": True,
            "sale_status": ON_SALE_STATUS,
        }
    if plan_id in _PAID_PLANS:
        return {
            "on_sale": False,
            "available_for_purchase": False,
            "sale_status": DRAFT_SALE_STATUS,
        }
    return {
        "on_sale": False,
        "available_for_purchase": False,
        "sale_status": DISCONTINUED_SALE_STATUS,
    }


def paid_plan_purchasable(plan_id: str, env: Mapping[str, str] | None = None) -> bool:
    """Paid monthly/yearly plans follow the 2026-12-27 owner approval."""
    if plan_id in _PAID_PLANS:
        return pricing_owner_approved(env)
    return False


def draft_purchase_blocked_message() -> str:
    return "定价方案尚未获主人最终审批，暂不可购买"
