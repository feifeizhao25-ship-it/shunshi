"""
顺时 ShunShi - 支付宝支付服务 (CN版)
支持: 创建订单 / 查询 / 退款 / 回调验证
生产代码不提供模拟支付；未配置商户凭据时明确失败。

产品 ID 矩阵:
  养心月付 / 养心年付 / 益阳月付 / 益阳年付 / 佳和月付 / 佳和年付
"""
from __future__ import annotations
import os
import time
import uuid
import hmac
import hashlib
import base64
import logging
import re
from datetime import datetime, timedelta
from typing import Optional
from decimal import Decimal

from pydantic import BaseModel

logger = logging.getLogger(__name__)

# ==================== 配置 ====================

ALIPAY_MODE = os.getenv("ALIPAY_MODE", "production")  # sandbox / production

ALIPAY_APP_ID = os.getenv("ALIPAY_APP_ID", "")
ALIPAY_SELLER_ID = os.getenv("ALIPAY_SELLER_ID", "")
ALIPAY_PRIVATE_KEY = os.getenv("ALIPAY_PRIVATE_KEY", "")
ALIPAY_PUBLIC_KEY = os.getenv("ALIPAY_PUBLIC_KEY", "")
ALIPAY_NOTIFY_URL = os.getenv("ALIPAY_NOTIFY_URL", "https://api.shunshi.cn/api/v1/payments/alipay/notify")
ALIPAY_RETURN_URL = os.getenv("ALIPAY_RETURN_URL", "https://app.shunshi.cn/payment/success")

# 沙箱网关
ALIPAY_GATEWAY = {
    "production": "https://openapi.alipay.com/gateway.do",
    "sandbox": "https://openapi-sandbox.dl.alipaydev.com/gateway.do",
}

# ==================== 产品定义 ====================

from app.entitlements import family_seats_for_plan as _family_seats_for_plan

_FAMILY_SEATS = _family_seats_for_plan("jiahe")

ALIPAY_PRODUCTS: dict[str, dict] = {
    # 0S3 在售（年付唯一）
    "content_yearly": {
        "product_id": "shunshi_content_yearly",
        "name": "内容订阅·年付",
        "tier": "yangxin",
        "price": Decimal("399.00"),
        "currency": "CNY",
        "duration_days": 365,
        "max_family_seats": 0,
        "on_sale": False,  # 草稿，待主人定
        "available_for_purchase": False,
        "sale_status": "草稿，待主人定",
    },
    "member_yearly": {
        "product_id": "shunshi_member_yearly",
        "name": "会员·年付",
        "tier": "yiyang",
        "price": Decimal("888.00"),
        "currency": "CNY",
        "duration_days": 365,
        "max_family_seats": 0,
        "on_sale": False,  # 草稿，待主人定
        "available_for_purchase": False,
        "sale_status": "草稿，待主人定",
    },
    # 以下为停售旧 SKU：订阅接口已拒绝下单，仅保留以便旧订单回调 / 对账识别金额
    "yangxin_monthly": {
        "product_id": "shunshi_yangxin_monthly",
        "name": "养心·月付",
        "tier": "yangxin",
        "price": Decimal("29.00"),
        "currency": "CNY",
        "duration_days": 30,
        "max_family_seats": 0,
        "on_sale": False,
    },
    "yangxin_yearly": {
        "product_id": "shunshi_yangxin_yearly",
        "name": "养心·年付",
        "tier": "yangxin",
        "price": Decimal("199.00"),
        "currency": "CNY",
        "duration_days": 365,
        "max_family_seats": 0,
        "on_sale": False,
    },
    "yiyang_monthly": {
        "product_id": "shunshi_yiyang_monthly",
        "name": "颐养·月付",
        "tier": "yiyang",
        "price": Decimal("59.00"),
        "currency": "CNY",
        "duration_days": 30,
        "max_family_seats": 0,
        "on_sale": False,
    },
    "yiyang_yearly": {
        "product_id": "shunshi_yiyang_yearly",
        "name": "颐养·年付",
        "tier": "yiyang",
        "price": Decimal("399.00"),
        "currency": "CNY",
        "duration_days": 365,
        "max_family_seats": 0,
        "on_sale": False,
    },
    "family_monthly": {
        "product_id": "shunshi_family_monthly",
        "name": "家和·月付",
        "tier": "jiahe",
        "price": Decimal("99.00"),
        "currency": "CNY",
        "duration_days": 30,
        "max_family_seats": _FAMILY_SEATS,  # 唯一口径：注册表 family tier（含购买人 3 人 → 2 位家人）
        "on_sale": False,
    },
    "family_yearly": {
        "product_id": "shunshi_family_yearly",
        "name": "家和·年付",
        "tier": "jiahe",
        "price": Decimal("699.00"),
        "currency": "CNY",
        "duration_days": 365,
        "max_family_seats": _FAMILY_SEATS,  # 唯一口径：注册表 family tier（含购买人 3 人 → 2 位家人）
        "on_sale": False,
    },
}


def purchasable_alipay_product(product_sku: str) -> dict:
    """新订单只能使用已获主人审批的在售年付。停售 SKU 仍留在目录里给旧回调对账。"""
    from app.services.pricing_approval import draft_purchase_blocked_message, paid_plan_purchasable

    product = ALIPAY_PRODUCTS.get(product_sku)
    if not product:
        raise ValueError("该商品已停售，请选择内容订阅或会员年付")
    if product_sku in {"content_yearly", "member_yearly"}:
        if not paid_plan_purchasable(product["tier"]):
            raise ValueError(draft_purchase_blocked_message())
        return product
    if not product.get("on_sale"):
        raise ValueError("该商品已停售，请选择内容订阅或会员年付")
    return product


# ==================== 数据模型 ====================

def alipay_amount_cents(value: str) -> int:
    """按人民币分精确解析；不接受舍入、指数、非有限值或负数。"""
    if not isinstance(value, str) or not re.fullmatch(r"[0-9]{1,9}(?:\.[0-9]{1,2})?", value):
        raise ValueError("支付金额格式无效")
    cents = int(Decimal(value) * 100)
    if cents <= 0:
        raise ValueError("支付金额必须大于零")
    return cents

class AlipayOrderResult(BaseModel):
    """支付宝订单创建结果"""
    order_no: str
    pay_url: str
    total_amount: str
    product_id: str
    mode: str


class AlipayQueryResult(BaseModel):
    """支付宝订单查询结果"""
    order_no: str
    trade_no: str
    trade_status: str  # WAIT_BUYER_PAY / TRADE_SUCCESS / TRADE_CLOSED
    total_amount: str
    buyer_id: str


class AlipayRefundResult(BaseModel):
    """支付宝退款结果"""
    order_no: str
    refund_no: str
    refund_amount: str
    refund_status: str


class AlipayNotifyData(BaseModel):
    """支付宝回调数据。refund_fee / gmt_refund / out_biz_no 来自同一份已验签参数。"""
    out_trade_no: str
    trade_no: str
    trade_status: str
    total_amount: str
    buyer_id: str
    passback_params: str = ""
    gmt_payment: str = ""
    refund_fee: str = ""
    gmt_refund: str = ""
    out_biz_no: str = ""


# ==================== 服务实现 ====================

class AlipayService:
    """支付宝支付服务"""

    def __init__(self) -> None:
        self.mode = ALIPAY_MODE
        self.gateway = ALIPAY_GATEWAY.get(self.mode, ALIPAY_GATEWAY["production"])
        self._client = None

    def _get_client(self):
        """延迟初始化支付宝 SDK 客户端"""
        if self._client:
            return self._client

        if self.mode not in {"sandbox", "production"}:
            raise RuntimeError("ALIPAY_MODE 必须是 sandbox 或 production")

        if not all((ALIPAY_APP_ID, ALIPAY_SELLER_ID, ALIPAY_PRIVATE_KEY, ALIPAY_PUBLIC_KEY)):
            raise RuntimeError("支付宝商户配置不完整")

        try:
            from alipay import AliPay
            self._client = AliPay(
                appid=ALIPAY_APP_ID,
                app_notify_url=ALIPAY_NOTIFY_URL,
                app_private_key_string=ALIPAY_PRIVATE_KEY,
                alipay_public_key_string=ALIPAY_PUBLIC_KEY,
                sign_type="RSA2",
                debug=(self.mode == "sandbox"),
            )
            logger.info(f"[Alipay] SDK 初始化完成 (mode={self.mode})")
            return self._client
        except ImportError:
            raise RuntimeError("支付宝 SDK 未安装")

    def create_order(
        self,
        product_sku: str,
        user_id: str,
        return_url: Optional[str] = None,
    ) -> AlipayOrderResult:
        """创建支付订单

        Args:
            product_sku: 产品 SKU，如 yangxin_monthly
            user_id: 用户 ID
            return_url: 支付完成跳转 URL

        Returns:
            AlipayOrderResult
        """
        product = purchasable_alipay_product(product_sku)

        order_no = f"AP{datetime.now().strftime('%Y%m%d%H%M%S')}{uuid.uuid4().hex[:8]}"
        total_amount = str(product["price"])

        client = self._get_client()

        if client:
            # 真实支付宝调用
            pay_url = client.api_alipay_trade_page_pay(
                out_trade_no=order_no,
                total_amount=total_amount,
                subject=product["name"],
                return_url=return_url or ALIPAY_RETURN_URL,
                notify_url=ALIPAY_NOTIFY_URL,
                passback_params=f"user_id={user_id}&sku={product_sku}",
            )
            logger.info(f"[Alipay] 创建订单: {order_no}, sku={product_sku}")

        return AlipayOrderResult(
            order_no=order_no,
            pay_url=pay_url,
            total_amount=total_amount,
            product_id=product["product_id"],
            mode=self.mode,
        )

    def query_order(self, order_no: str) -> AlipayQueryResult:
        """查询订单状态"""
        client = self._get_client()

        if client:
            result = client.api_alipay_trade_query(out_trade_no=order_no)
            return AlipayQueryResult(
                order_no=result.get("out_trade_no", order_no),
                trade_no=result.get("trade_no", ""),
                trade_status=result.get("trade_status", "UNKNOWN"),
                total_amount=result.get("total_amount", "0.00"),
                buyer_id=result.get("buyer_id", ""),
            )

    def refund(
        self,
        order_no: str,
        refund_amount: str,
        refund_reason: str = "用户申请退款",
    ) -> AlipayRefundResult:
        """申请退款"""
        client = self._get_client()
        refund_no = f"RF{datetime.now().strftime('%Y%m%d%H%M%S')}{uuid.uuid4().hex[:8]}"

        if client:
            result = client.api_alipay_trade_refund(
                out_trade_no=order_no,
                refund_amount=refund_amount,
                refund_reason=refund_reason,
                out_request_no=refund_no,
            )
            return AlipayRefundResult(
                order_no=order_no,
                refund_no=refund_no,
                refund_amount=refund_amount,
                refund_status="SUCCESS" if result.get("code") == "10000" else "FAILED",
            )

    def verify_notify(self, params: dict) -> AlipayNotifyData:
        """验证支付宝回调签名并解析数据"""
        if not ALIPAY_APP_ID or not ALIPAY_SELLER_ID:
            raise RuntimeError("支付宝商户配置不完整")
        params = dict(params)
        signature = params.pop("sign", None)
        sign_type = params.pop("sign_type", None)
        if not isinstance(signature, str) or not signature.strip() or sign_type != "RSA2":
            raise ValueError("支付宝回调签名参数无效")
        client = self._get_client()
        if client is None:
            raise RuntimeError("支付宝验签服务不可用")
        try:
            is_valid = client.verify(params, signature)
        except Exception as exc:
            raise ValueError("支付宝回调签名验证失败") from exc
        if not is_valid:
            raise ValueError("支付宝回调签名验证失败")
        if params.get("app_id") != ALIPAY_APP_ID or params.get("seller_id") != ALIPAY_SELLER_ID:
            raise ValueError("支付宝应用或收款商户不匹配")
        for key in ("out_trade_no", "trade_no"):
            value = params.get(key)
            if not isinstance(value, str) or not value.strip() or value != value.strip():
                raise ValueError("支付宝交易标识缺失或无效")
        if params.get("trade_status") not in {"WAIT_BUYER_PAY", "TRADE_SUCCESS", "TRADE_FINISHED", "TRADE_CLOSED"}:
            raise ValueError("支付宝交易状态无效")
        alipay_amount_cents(params.get("total_amount"))

        return AlipayNotifyData(
            out_trade_no=params.get("out_trade_no", ""),
            trade_no=params.get("trade_no", ""),
            trade_status=params.get("trade_status", ""),
            total_amount=params.get("total_amount", "0.00"),
            buyer_id=params.get("buyer_id", ""),
            passback_params=params.get("passback_params", ""),
            gmt_payment=params.get("gmt_payment", ""),
            refund_fee=str(params.get("refund_fee") or ""),
            gmt_refund=str(params.get("gmt_refund") or ""),
            out_biz_no=str(params.get("out_biz_no") or ""),
        )


# ==================== PaymentGateway 适配器 ====================


class AlipayGateway:
    """Alipay PaymentGateway 适配器 — 委托给 AlipayService 单例"""

    def __init__(self) -> None:
        self._svc = alipay_service

    async def create_order(self, user_id: str, amount: float, currency: str,
                           description: str, metadata: dict = None) -> "PaymentResult":  # noqa: F821
        """创建支付订单"""
        from .payment_gateway import PaymentResult
        try:
            sku = (metadata or {}).get("sku")
            if not isinstance(sku, str) or not sku:
                return PaymentResult(
                    success=False, order_id="", amount=amount, currency=currency,
                    message="缺少在售商品",
                )
            result = self._svc.create_order(product_sku=sku, user_id=user_id)
            return PaymentResult(
                success=True,
                order_id=result.order_no,
                transaction_id=result.order_no,
                amount=float(result.total_amount),
                currency=currency,
                message="Alipay order created",
                raw_response={"pay_url": result.pay_url, "mode": result.mode},
            )
        except Exception as e:
            return PaymentResult(
                success=False, order_id="", amount=amount, currency=currency,
                message=str(e),
            )

    async def verify_callback(self, request_data: dict) -> "PaymentResult":  # noqa: F821
        """验证支付回调"""
        from .payment_gateway import PaymentResult
        try:
            notify = self._svc.verify_notify(params=dict(request_data))
            return PaymentResult(
                success=notify.trade_status == "TRADE_SUCCESS",
                order_id=notify.out_trade_no,
                transaction_id=notify.trade_no,
                amount=float(notify.total_amount),
                currency="CNY",
                message=notify.trade_status,
                raw_response=notify.model_dump(),
            )
        except Exception as e:
            return PaymentResult(success=False, order_id="", message=str(e))

    async def query_order(self, order_id: str) -> "PaymentResult":  # noqa: F821
        """查询订单状态"""
        from .payment_gateway import PaymentResult
        try:
            result = self._svc.query_order(order_no=order_id)
            return PaymentResult(
                success=result.trade_status == "TRADE_SUCCESS",
                order_id=result.order_no,
                transaction_id=result.trade_no,
                amount=float(result.total_amount),
                currency="CNY",
                message=result.trade_status,
            )
        except Exception as e:
            return PaymentResult(success=False, order_id=order_id, message=str(e))

    async def refund(self, order_id: str, amount: float, reason: str = "") -> "RefundResult":  # noqa: F821
        """发起退款"""
        from .payment_gateway import RefundResult
        try:
            result = self._svc.refund(
                order_no=order_id, refund_amount=str(amount), refund_reason=reason,
            )
            return RefundResult(
                success=result.refund_status == "SUCCESS",
                refund_id=result.refund_no,
                amount=float(result.refund_amount),
                message=result.refund_status,
            )
        except Exception as e:
            return RefundResult(success=False, amount=amount, message=str(e))

    async def verify_webhook(self, headers: dict, body: bytes) -> "PaymentResult":  # noqa: F821
        """验证 Webhook 签名 — 支付宝通过回调参数验签"""
        from .payment_gateway import PaymentResult
        try:
            import json
            data = json.loads(body) if isinstance(body, bytes) else body
            notify = self._svc.verify_notify(params=dict(data))
            return PaymentResult(
                success=notify.trade_status == "TRADE_SUCCESS",
                order_id=notify.out_trade_no,
                transaction_id=notify.trade_no,
                amount=float(notify.total_amount),
                currency="CNY",
                message=notify.trade_status,
                raw_response=notify.model_dump(),
            )
        except Exception as e:
            return PaymentResult(success=False, order_id="", message=str(e))


# ==================== 单例 ====================

alipay_service = AlipayService()
