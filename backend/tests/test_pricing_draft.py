"""未获主人最终审批的 ¥399 / ¥888 年付不得标为在售，也不得下单收费。"""
from app.services.pricing_approval import (
    DRAFT_SALE_STATUS,
    draft_purchase_blocked_message,
    paid_plan_purchasable,
    plan_sale_fields,
    pricing_owner_approved,
)


def test_pricing_flag_defaults_closed_and_accepts_only_explicit_open_values():
    assert pricing_owner_approved({}) is False
    assert pricing_owner_approved({"SHUNSHI_PRICING_OWNER_APPROVED": ""}) is False
    assert pricing_owner_approved({"SHUNSHI_PRICING_OWNER_APPROVED": "0"}) is False
    assert pricing_owner_approved({"SHUNSHI_PRICING_OWNER_APPROVED": "1"}) is True
    assert pricing_owner_approved({"SHUNSHI_PRICING_OWNER_APPROVED": "approved"}) is True


def test_unapproved_yearly_plans_are_draft_not_purchasable():
    for plan_id in ("yangxin", "yiyang"):
        fields = plan_sale_fields(plan_id, {})
        assert fields["on_sale"] is False
        assert fields["available_for_purchase"] is False
        assert fields["sale_status"] == DRAFT_SALE_STATUS
        assert paid_plan_purchasable(plan_id, {}) is False


def test_plans_api_marks_unapproved_prices_as_draft(client, auth_headers, monkeypatch):
    monkeypatch.delenv("SHUNSHI_PRICING_OWNER_APPROVED", raising=False)
    response = client.get("/api/v1/subscription/plans", headers=auth_headers)
    assert response.status_code == 200
    plans = {item["id"]: item for item in response.json()["data"]}
    for plan_id, price in (("yangxin", 399), ("yiyang", 888)):
        assert plans[plan_id]["price_yearly"] == price
        assert plans[plan_id]["on_sale"] is False
        assert plans[plan_id]["available_for_purchase"] is False
        assert plans[plan_id]["sale_status"] == DRAFT_SALE_STATUS
    assert plans["jiahe"]["on_sale"] is False
    assert plans["free"]["on_sale"] is True


def test_products_and_membership_and_alipay_mark_draft(client, auth_headers, monkeypatch):
    monkeypatch.delenv("SHUNSHI_PRICING_OWNER_APPROVED", raising=False)

    products = client.get(
        "/api/v1/subscription/products", headers=auth_headers, params={"platform": "alipay"}
    ).json()["data"]["products"]
    assert {item["product_id"] for item in products} == {"content_yearly", "member_yearly"}
    for item in products:
        assert item["on_sale"] is False
        assert item["available_for_purchase"] is False
        assert item["sale_status"] == DRAFT_SALE_STATUS

    tiers = client.get("/api/v1/membership/tiers").json()["data"]["tiers"]
    paid = [row for row in tiers if row["tier"] in {"yangxin", "yiyang"}]
    assert {row["tier"] for row in paid} == {"yangxin", "yiyang"}
    for row in paid:
        assert row["on_sale"] is False
        assert row["available_for_purchase"] is False
        assert row["sale_status"] == DRAFT_SALE_STATUS

    alipay = client.get("/api/v1/payments/alipay/products").json()["data"]
    assert {row["sku"] for row in alipay} == {"content_yearly", "member_yearly"}
    for row in alipay:
        assert row["on_sale"] is False
        assert row["available_for_purchase"] is False
        assert row["sale_status"] == DRAFT_SALE_STATUS


def test_create_order_refuses_unapproved_pricing_without_calling_provider(
    client, auth_headers, monkeypatch
):
    monkeypatch.delenv("SHUNSHI_PRICING_OWNER_APPROVED", raising=False)
    called = {"n": 0}

    def _boom(*_a, **_k):
        called["n"] += 1
        raise AssertionError("payment provider must not be called")

    monkeypatch.setattr("app.services.alipay_service.alipay_service.create_order", _boom)
    response = client.post(
        "/api/v1/subscription/create-order",
        headers=auth_headers,
        json={"product_id": "content_yearly", "platform": "alipay"},
    )
    assert response.status_code == 403
    assert response.json()["detail"] == draft_purchase_blocked_message()
    assert called["n"] == 0

    member = client.post(
        "/api/v1/subscription/create-order",
        headers=auth_headers,
        json={"product_id": "member_yearly", "platform": "alipay"},
    )
    assert member.status_code == 403
    assert member.json()["detail"] == draft_purchase_blocked_message()
    assert called["n"] == 0


def test_alipay_purchasable_helper_blocks_draft_prices(monkeypatch):
    import pytest
    from app.services.alipay_service import purchasable_alipay_product

    monkeypatch.delenv("SHUNSHI_PRICING_OWNER_APPROVED", raising=False)
    with pytest.raises(ValueError, match="尚未获主人最终审批"):
        purchasable_alipay_product("content_yearly")
    with pytest.raises(ValueError, match="尚未获主人最终审批"):
        purchasable_alipay_product("member_yearly")
