"""主人 2026-12-27 拍板：免费 / 养心 ¥28·¥280 / 颐养 ¥68·¥680 / 家和 ¥128·¥1280，月付与年付均在售。

0S3 的 ¥399 / ¥888 年付 SKU 停售，仅供旧订单对账与已购用户保留权益。
"""
from decimal import Decimal

from app.entitlements import tier_for_product
from app.router.subscription import SUBSCRIPTION_PLANS, SUBSCRIPTION_PRODUCTS, _product_id_to_plan
from app.services.alipay_service import ALIPAY_PRODUCTS, purchasable_alipay_product
from app.services.membership_status import _PRODUCT_PLANS
from app.services.pricing_approval import OWNER_APPROVED_ON


ON_SALE = {
    ("yangxin_monthly", "alipay", 2800, 30), ("yangxin_yearly", "alipay", 28000, 365),
    ("yangxin_monthly", "wechat", 2800, 30), ("yangxin_yearly", "wechat", 28000, 365),
    ("yangxin_apple_monthly", "apple", 2800, 30), ("yangxin_apple_yearly", "apple", 28000, 365),
    ("yiyang_monthly", "alipay", 6800, 30), ("yiyang_yearly", "alipay", 68000, 365),
    ("yiyang_monthly", "wechat", 6800, 30), ("yiyang_yearly", "wechat", 68000, 365),
    ("yiyang_apple_monthly", "apple", 6800, 30), ("yiyang_apple_yearly", "apple", 68000, 365),
    ("jiahe_monthly", "alipay", 12800, 30), ("jiahe_yearly", "alipay", 128000, 365),
    ("jiahe_monthly", "wechat", 12800, 30), ("jiahe_yearly", "wechat", 128000, 365),
    ("jiahe_apple_monthly", "apple", 12800, 30), ("jiahe_apple_yearly", "apple", 128000, 365),
}


def test_owner_approval_date_is_recorded():
    assert OWNER_APPROVED_ON == "2026-12-27"


def test_monthly_and_yearly_paid_products_on_sale():
    on_sale = {(p["product_id"], p["platform"], p["price_cents"], p["duration_days"])
               for p in SUBSCRIPTION_PRODUCTS if p["status"] == "active"}
    assert on_sale == ON_SALE


def test_plan_names_and_approved_prices():
    assert SUBSCRIPTION_PLANS["yangxin"]["name"] == "养心版"
    assert SUBSCRIPTION_PLANS["yiyang"]["name"] == "颐养版"
    assert SUBSCRIPTION_PLANS["jiahe"]["name"] == "家和版"
    assert SUBSCRIPTION_PLANS["yangxin"]["price"] == 28
    assert SUBSCRIPTION_PLANS["yangxin"]["price_yearly"] == 280
    assert SUBSCRIPTION_PLANS["yiyang"]["price"] == 68
    assert SUBSCRIPTION_PLANS["yiyang"]["price_yearly"] == 680
    assert SUBSCRIPTION_PLANS["jiahe"]["price"] == 128
    assert SUBSCRIPTION_PLANS["jiahe"]["price_yearly"] == 1280
    assert SUBSCRIPTION_PLANS["yangxin"]["price_cents"] == 2800
    assert SUBSCRIPTION_PLANS["yiyang"]["price_yearly_cents"] == 68000
    assert SUBSCRIPTION_PLANS["jiahe"]["on_sale"] is True
    assert not any("陪伴" in p["name"] for p in SUBSCRIPTION_PRODUCTS)
    assert not any(p["price_cents"] == 198800 for p in SUBSCRIPTION_PRODUCTS)


def test_alipay_catalogue_has_approved_prices():
    assert str(ALIPAY_PRODUCTS["yangxin_monthly"]["price"]) == "28.00"
    assert str(ALIPAY_PRODUCTS["yangxin_yearly"]["price"]) == "280.00"
    assert str(ALIPAY_PRODUCTS["yiyang_monthly"]["price"]) == "68.00"
    assert str(ALIPAY_PRODUCTS["yiyang_yearly"]["price"]) == "680.00"
    assert str(ALIPAY_PRODUCTS["jiahe_monthly"]["price"]) == "128.00"
    assert str(ALIPAY_PRODUCTS["jiahe_yearly"]["price"]) == "1280.00"
    assert str(ALIPAY_PRODUCTS["content_yearly"]["price"]) == "399.00"
    assert ALIPAY_PRODUCTS["content_yearly"]["on_sale"] is False


def test_legacy_purchasers_keep_entitlements():
    for sku, tier in (("shunshi_yangxin_monthly", "plus"), ("shunshi_yiyang_yearly", "pro"),
                      ("shunshi_family_yearly", "family"), ("jiahe_monthly", "family"),
                      ("content_yearly", "plus"), ("member_yearly", "pro")):
        assert tier_for_product(sku) == tier
    assert _product_id_to_plan("com.shunshi.jiahe.monthly") == "jiahe"
    assert _product_id_to_plan("com.shunshi.family.yearly") == "jiahe"


def test_new_products_map_to_paid_tiers_everywhere():
    for sku in ("shunshi_yangxin_yearly", "yangxin_yearly", "yangxin_apple_yearly",
                "yangxin_monthly", "com.shunshi.yangxin.monthly",
                "content_yearly", "com.shunshi.content.yearly"):
        assert tier_for_product(sku) == "plus" and _PRODUCT_PLANS[sku] == "yangxin"
    for sku in ("shunshi_yiyang_yearly", "yiyang_yearly", "yiyang_apple_yearly",
                "yiyang_monthly", "com.shunshi.yiyang.yearly",
                "member_yearly", "com.shunshi.member.yearly"):
        assert tier_for_product(sku) == "pro" and _PRODUCT_PLANS[sku] == "yiyang"
    assert _product_id_to_plan("com.shunshi.member.yearly") == "yiyang"
    assert _product_id_to_plan("jiahe_apple_monthly") == "jiahe"


def test_legacy_0s3_sku_cannot_be_ordered(client, auth_headers):
    r = client.post("/api/v1/subscription/create-order", headers=auth_headers,
                    json={"product_id": "content_yearly", "platform": "alipay"})
    assert r.status_code == 410 and "停售" in r.json()["detail"]
    r = client.post("/api/v1/subscription/create-order", headers=auth_headers,
                    json={"product_id": "member_yearly", "platform": "alipay"})
    assert r.status_code == 410 and "停售" in r.json()["detail"]


def test_alipay_public_catalogue_lists_monthly_and_yearly(client):
    response = client.get("/api/v1/payments/alipay/products")
    assert response.status_code == 200
    rows = response.json()["data"]
    assert {(row["sku"], row["price"], row["period"]) for row in rows} == {
        ("yangxin_monthly", "28.00", "month"),
        ("yangxin_yearly", "280.00", "year"),
        ("yiyang_monthly", "68.00", "month"),
        ("yiyang_yearly", "680.00", "year"),
        ("jiahe_monthly", "128.00", "month"),
        ("jiahe_yearly", "1280.00", "year"),
    }
    by_sku = {row["sku"]: row for row in rows}
    assert by_sku["jiahe_yearly"]["max_family_seats"] == 2
    assert all(row["on_sale"] is True for row in rows)


def test_discontinued_alipay_sku_cannot_open_a_new_order():
    import pytest
    for sku in ("content_yearly", "member_yearly", "jiahe"):
        with pytest.raises(ValueError, match="停售"):
            purchasable_alipay_product(sku)
    assert purchasable_alipay_product("yangxin_monthly")["price"] == Decimal("28.00")
    assert purchasable_alipay_product("jiahe_yearly")["price"] == Decimal("1280.00")
    assert purchasable_alipay_product("family_yearly")["price"] == Decimal("1280.00")


def test_subscription_products_offer_three_paid_tiers(client, auth_headers):
    response = client.get("/api/v1/subscription/products", headers=auth_headers, params={"platform": "alipay"})
    assert response.status_code == 200
    body = response.json()["data"]
    assert body["tiers"] == ["free", "yangxin", "yiyang", "jiahe"]
    products = body["products"]
    assert {item["product_id"] for item in products} == {
        "yangxin_monthly", "yangxin_yearly",
        "yiyang_monthly", "yiyang_yearly",
        "jiahe_monthly", "jiahe_yearly",
    }
    by_id = {item["product_id"]: item for item in products}
    assert by_id["yangxin_monthly"]["price_cents"] == 2800
    assert by_id["yangxin_yearly"]["price_cents"] == 28000
    assert by_id["yiyang_monthly"]["price_cents"] == 6800
    assert by_id["jiahe_yearly"]["price_cents"] == 128000
    assert by_id["yangxin_monthly"]["period_name"] == "月"
    assert by_id["yangxin_yearly"]["period_name"] == "年"
    for item in products:
        assert item["on_sale"] is True
        assert "无限" not in item["description"]
        assert "深度" not in item["description"]


def test_plan_list_shows_four_tiers_with_monthly_and_yearly(client, auth_headers):
    response = client.get("/api/v1/subscription/plans", headers=auth_headers)
    assert response.status_code == 200
    plans = {item["id"]: item for item in response.json()["data"]}
    assert set(plans) == {"free", "yangxin", "yiyang", "jiahe"}
    assert plans["jiahe"]["on_sale"] is True
    assert plans["yangxin"]["price"] == 28 and plans["yangxin"]["price_yearly"] == 280
    assert plans["yiyang"]["price"] == 68 and plans["yiyang"]["price_yearly"] == 680
    assert plans["jiahe"]["price"] == 128 and plans["jiahe"]["price_yearly"] == 1280


def test_create_order_accepts_plan_and_billing_period(client, auth_headers):
    monthly = client.post(
        "/api/v1/subscription/create-order",
        headers=auth_headers,
        json={"plan": "yangxin", "billing": "month", "platform": "alipay"},
    )
    assert monthly.status_code == 200, monthly.text
    assert monthly.json()["data"]["amount_cents"] == 2800

    yearly = client.post(
        "/api/v1/subscription/create-order",
        headers=auth_headers,
        json={"plan": "jiahe", "duration_months": 12, "platform": "alipay"},
    )
    assert yearly.status_code == 200, yearly.text
    assert yearly.json()["data"]["amount_cents"] == 128000
