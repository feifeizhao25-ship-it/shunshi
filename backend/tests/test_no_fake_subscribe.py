"""REQ-S18: creating an order must not mark the user subscribed on the device.

Real store payment is not wired here. The local flag may still follow a status read.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_purchase_handlers_do_not_grant_a_local_subscription():
    global_page = (
        ROOT / "android-global/lib/presentation/pages/subscription/subscription_page_v2.dart"
    ).read_text(encoding="utf-8")
    ios_page = (
        ROOT / "ios-cn/lib/presentation/pages/subscription/subscription_page.dart"
    ).read_text(encoding="utf-8")
    assert "_simulatePaymentSuccess" not in global_page
    assert "setBool('is_subscribed', true)" not in global_page
    assert "setBool('is_subscribed', true)" not in ios_page
    assert "订阅成功" not in ios_page
    assert "_showOrderPendingDialog" in ios_page
    assert "付款还没有确认" in ios_page
    assert "setBool('is_subscribed', isActive)" in ios_page
