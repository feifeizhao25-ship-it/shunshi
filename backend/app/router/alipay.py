"""
暖时禾 ShunShi - 支付宝支付 API (CN版)
路由: /api/v1/payments/alipay/*
"""
import logging
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Request, Query
from fastapi.responses import PlainTextResponse
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.database.db import get_db
from app.deps import current_user, get_session
from app.simple_models import User

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/v1/payments/alipay", tags=["Alipay支付"])


def _active_payment_user(user_id: str = Depends(current_user), session: Session = Depends(get_session)):
    if session.get(User, user_id) is None:
        raise HTTPException(status_code=401, detail="账号已不存在，请重新登录")
    return user_id


# ==================== 请求模型 ====================

class CreateAlipayOrderRequest(BaseModel):
    product_sku: str  # yangxin_monthly / yiyang_yearly / family_monthly etc.
    user_id: str
    return_url: Optional[str] = None


class QueryOrderRequest(BaseModel):
    order_no: str


class RefundRequest(BaseModel):
    order_no: str = Field(min_length=1, max_length=128)
    refund_amount: str = Field(min_length=1, max_length=16)
    refund_reason: str = Field(default="用户申请退款", min_length=1, max_length=500)


# ==================== API 端点 ====================

@router.get("/products")
async def list_products():
    """列出所有支付宝产品"""
    from app.services.alipay_service import ALIPAY_PRODUCTS, ON_SALE_ALIPAY_SKUS
    from app.services.pricing_approval import plan_sale_fields

    products = []
    for sku in ON_SALE_ALIPAY_SKUS:
        product = ALIPAY_PRODUCTS[sku]
        sale = plan_sale_fields(product["tier"])
        yearly = product["duration_days"] >= 365
        products.append({
            "sku": sku,
            "product_id": product["product_id"],
            "name": product["name"],
            "tier": product["tier"],
            "price": str(product["price"]),
            "currency": product["currency"],
            "duration_days": product["duration_days"],
            "period": "year" if yearly else "month",
            "max_family_seats": product["max_family_seats"],
            "on_sale": sale["on_sale"],
            "available_for_purchase": sale["available_for_purchase"],
            "sale_status": sale["sale_status"],
        })
    return {"success": True, "data": products}


@router.post("/create-order")
async def create_order(request: CreateAlipayOrderRequest):
    """停用旁路入口，订单统一由订阅状态机创建并持久化。"""
    raise HTTPException(status_code=410, detail="请使用 /api/v1/subscription/create-order")


@router.get("/query-order")
async def query_order(
    order_no: str = Query(...),
    user_id: str = Depends(_active_payment_user),
):
    """查询订单状态"""
    from app.services.alipay_service import alipay_service

    _require_order_owner(order_no, user_id)
    result = alipay_service.query_order(order_no=order_no)
    return {"success": True, "data": result.model_dump()}


@router.post("/refund", status_code=202)
async def refund_order(
    request: RefundRequest,
    user_id: str = Depends(_active_payment_user),
):
    """登记退款申请；商户退款与权益结算尚未完成时不得宣称退款成功。"""
    from app.services.refund_requests import submit_refund_request
    result = submit_refund_request(request.order_no, user_id,
        request.refund_amount, request.refund_reason)
    return {"success": True, "message": "退款申请已记录，退款尚未执行", "data": result}


@router.get("/refund")
async def query_refund_request(order_no: str = Query(...), user_id: str = Depends(_active_payment_user)):
    from app.services.refund_requests import get_refund_request
    return {"success": True, "data": get_refund_request(order_no, user_id)}


def _require_order_owner(order_no: str, user_id: str) -> None:
    row = get_db().execute(
        "SELECT user_id FROM payment_orders WHERE order_no = ?", (order_no,)
    ).fetchone()
    if not row or row["user_id"] != user_id:
        raise HTTPException(status_code=404, detail="订单不存在")


@router.post("/notify")
async def alipay_notify(request: Request):
    """支付宝回调通知"""
    from app.services.alipay_service import alipay_service, alipay_amount_cents

    # 解析表单数据
    form_data = await request.form()
    if len(list(form_data.multi_items())) != len(form_data):
        raise HTTPException(status_code=400, detail="支付通知包含重复参数")
    params = dict(form_data)

    try:
        notify_data = alipay_service.verify_notify(params)
    except ValueError:
        logger.warning("[Alipay] 回调校验失败")
        raise HTTPException(status_code=400, detail="签名验证失败")
    except RuntimeError:
        raise HTTPException(status_code=503, detail="支付宝通知验证服务不可用")

    trade_status = notify_data.trade_status
    out_trade_no = notify_data.out_trade_no
    if not out_trade_no or not notify_data.trade_no:
        raise HTTPException(status_code=400, detail="支付宝交易标识缺失")

    from app.services.refund_settlement import is_alipay_refund_notice, apply_verified_alipay_refund
    if is_alipay_refund_notice(notify_data):
        apply_verified_alipay_refund(request, notify_data)
        return PlainTextResponse("success")

    if trade_status in {"TRADE_SUCCESS", "TRADE_FINISHED"}:
        from app.services.payment_activation import activate_verified_domestic_payment
        try:
            amount_cents = alipay_amount_cents(notify_data.total_amount)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail="支付金额格式无效") from exc
        activate_verified_domestic_payment(
            request, order_no=out_trade_no, transaction_id=notify_data.trade_no,
            amount_cents=amount_cents, provider="alipay",
        )
        return PlainTextResponse("success")

    # 支付宝要求返回 success
    return PlainTextResponse("success")
