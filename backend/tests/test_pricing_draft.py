"""主人 2026-12-27 已拍板定价。默认展示月付与年付；显式关闭审批开关时不得下单。"""
from app.services.pricing_approval import (
    DRAFT_SALE_STATUS,
    OWNER_APPROVED_ON,
    draft_purchase_blocked_message,
    paid_plan_purchasable,
    plan_sale_fields,
    pricing_owner_approved,
)


def test_owner_approval_is_recorded_and_kill_switch_still_works():
    assert OWNER_APPROVED_ON == "2026-12-27"
    assert pricing_owner_approved({}) is True
    assert pricing_owner_approved({"SHUNSHI_PRICING_OWNER_APPROVED": ""}) is True
    assert pricing_owner_approved({"SHUNSHI_PRICING_OWNER_APPROVED": "0"}) is False
    assert pricing_owner_approved({"SHUNSHI_PRICING_OWNER_APPROVED": "1"}) is True
    assert pricing_owner_approved({"SHUNSHI_PRICING_OWNER_APPROVED": "approved"}) is True


def test_approved_paid_plans_are_on_sale_by_default():
    for plan_id in ("yangxin", "yiyang", "jiahe"):
        fields = plan_sale_fields(plan_id, {})
        assert fields["on_sale"] is True
        assert fields["available_for_purchase"] is True
        assert paid_plan_purchasable(plan_id, {}) is True


def test_kill_switch_marks_paid_plans_as_draft():
    for plan_id in ("yangxin", "yiyang", "jiahe"):
        fields = plan_sale_fields(plan_id, {"SHUNSHI_PRICING_OWNER_APPROVED": "0"})
        assert fields["on_sale"] is False
        assert fields["available_for_purchase"] is False
        assert fields["sale_status"] == DRAFT_SALE_STATUS
        assert paid_plan_purchasable(plan_id, {"SHUNSHI_PRICING_OWNER_APPROVED": "0"}) is False


def test_plans_api_shows_approved_monthly_and_yearly_prices(client, auth_headers, monkeypatch):
    monkeypatch.delenv("SHUNSHI_PRICING_OWNER_APPROVED", raising=False)
    response = client.get("/api/v1/subscription/plans", headers=auth_headers)
    assert response.status_code == 200
    plans = {item["id"]: item for item in response.json()["data"]}
    assert plans["yangxin"]["price"] == 28 and plans["yangxin"]["price_yearly"] == 280
    assert plans["yiyang"]["price"] == 68 and plans["yiyang"]["price_yearly"] == 680
    assert plans["jiahe"]["price"] == 128 and plans["jiahe"]["price_yearly"] == 1280
    for plan_id in ("yangxin", "yiyang", "jiahe"):
        assert plans[plan_id]["on_sale"] is True
        assert plans[plan_id]["available_for_purchase"] is True
    assert plans["free"]["on_sale"] is True


def test_create_order_refuses_when_kill_switch_closed(client, auth_headers, monkeypatch):
    monkeypatch.setenv("SHUNSHI_PRICING_OWNER_APPROVED", "0")
    called = {"n": 0}

    def _boom(*_a, **_k):
        called["n"] += 1
        raise AssertionError("payment provider must not be called")

    monkeypatch.setattr("app.services.alipay_service.alipay_service.create_order", _boom)
    response = client.post(
        "/api/v1/subscription/create-order",
        headers=auth_headers,
        json={"product_id": "yangxin_yearly", "platform": "alipay"},
    )
    assert response.status_code == 403
    assert response.json()["detail"] == draft_purchase_blocked_message()
    assert called["n"] == 0
