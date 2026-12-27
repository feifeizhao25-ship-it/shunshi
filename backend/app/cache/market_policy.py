"""国内中文、国际英文。缓存键带上市场，两边不串。"""
from __future__ import annotations


def language_for_market(market: str) -> str:
    if market.strip().lower() in {"intl", "en", "global"}:
        return "en"
    return "zh"


def market_key_part(market: str) -> str:
    value = market.strip().lower() or "unset"
    return f"market:{value}"
