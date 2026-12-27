# 订阅系统 API 路由
# 生产级升级: SKU管理 · 支付状态机 · 权益中间件 · 过期回退 · 家庭席位
from fastapi import APIRouter, HTTPException, Query, Depends, Request, Header
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel, Field
from typing import Optional, List, Dict
from datetime import datetime, timedelta, timezone
from enum import Enum
import uuid
import json
import logging
import os
import secrets

from app.security import verify_token
from app.deps import current_user, get_session
from sqlalchemy.orm import Session
from decimal import Decimal, InvalidOperation

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/v1/subscription", tags=["订阅"])


def _plan_sale_fields(plan_id: str) -> dict:
    from app.services.pricing_approval import plan_sale_fields

    return plan_sale_fields(plan_id)

# ============ Bearer Scheme ============

_bearer_scheme = HTTPBearer(auto_error=False)


def _payment_user(
    request: Request,
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(_bearer_scheme),
    user_id: Optional[str] = Query(None),
) -> str:
    """Bind purchases to the authenticated account in production."""
    if credentials is not None:
        settings = getattr(request.app.state, "settings", None)
        if settings is None:
            if os.getenv("APP_ENV") == "testing":
                return user_id or "test-user"
            raise HTTPException(status_code=503, detail="认证配置不可用")
        return verify_token(settings, credentials.credentials)
    if os.getenv("APP_ENV") == "testing":
        return user_id or "test-user"
    raise HTTPException(status_code=401, detail="请先登录后购买")


# ============ 订单状态机 ============

class OrderStatus(str, Enum):
    """订单状态"""
    PENDING = "pending"
    PAID = "paid"
    FAILED = "failed"
    REFUNDED = "refunded"
    CANCELLED = "cancelled"
    EXPIRED = "expired"


VALID_TRANSITIONS: Dict[OrderStatus, List[OrderStatus]] = {
    OrderStatus.PENDING: [OrderStatus.PAID, OrderStatus.FAILED, OrderStatus.CANCELLED, OrderStatus.EXPIRED],
    OrderStatus.PAID: [OrderStatus.REFUNDED],
    OrderStatus.FAILED: [OrderStatus.PENDING],       # 允许重新支付
    OrderStatus.REFUNDED: [],
    OrderStatus.CANCELLED: [OrderStatus.PENDING],     # 允许重新下单
    OrderStatus.EXPIRED: [],
}


def transition_order(current: str, target: str) -> bool:
    """
    验证订单状态转换是否合法。

    Args:
        current: 当前状态 (OrderStatus value)
        target: 目标状态 (OrderStatus value)

    Returns:
        True 如果转换合法，False 否则
    """
    try:
        current_status = OrderStatus(current)
        target_status = OrderStatus(target)
    except ValueError:
        return False
    allowed = VALID_TRANSITIONS.get(current_status, [])
    return target_status in allowed


# ============ 订阅计划（4个层级） ============

TIER_ORDER = {"free": 0, "yangxin": 1, "yiyang": 2, "jiahe": 3}

SUBSCRIPTION_PLANS = {
    "free": {
        "id": "free",
        "name": "免费版",
        "price": 0,
        "price_cents": 0,
        "period": None,
        "features": {
            "basic_chat": True,
            "solar_terms": True,
            "unlimited_chat": False,
            "today_plan": False,
            "deep_suggestions": False,
            "weekly_summary": False,
            "family": False
        }
    },
    "yangxin": {
        "id": "yangxin",
        "name": "内容订阅",
        "price": None,         # 0S3：只卖年付，无月付
        "price_yearly": 399,   # 年付价格（CNY）
        "price_cents": None,
        "price_yearly_cents": 39900,
        "period": "year",
        "period_name": "年",
        "on_sale": False,      # 草稿，待主人定：未经最终审批不得标为在售
        "available_for_purchase": False,
        "sale_status": "草稿，待主人定",
        "features": {
            "basic_chat": True,
            "solar_terms": True,
            "unlimited_chat": True,
            "today_plan": True,
            "deep_suggestions": False,
            "weekly_summary": False,
            "family": False
        }
    },
    "yiyang": {
        "id": "yiyang",
        "name": "会员",
        "price": None,
        "price_yearly": 888,
        "price_cents": None,
        "price_yearly_cents": 88800,
        "period": "year",
        "period_name": "年",
        "on_sale": False,      # 草稿，待主人定：未经最终审批不得标为在售
        "available_for_purchase": False,
        "sale_status": "草稿，待主人定",
        "features": {
            "basic_chat": True,
            "solar_terms": True,
            "unlimited_chat": True,
            "today_plan": True,
            "deep_suggestions": False,
            "weekly_summary": False,
            "family": False
        }
    },
    "jiahe": {
        "id": "jiahe",
        "name": "家和版（已停售）",
        "on_sale": False,      # 0S3 不再售卖；只为已购用户保留权益
        "price": 99,
        "price_yearly": 699,
        "price_cents": 9900,
        "price_yearly_cents": 69900,
        "period": "month",
        "period_name": "月",
        "family_seats": 2,  # 实际值在下方按权益注册表覆盖（family_members=3 含购买人 → 可绑定 2 位）
        "features": {
            "basic_chat": True,
            "solar_terms": True,
            "unlimited_chat": True,
            "today_plan": True,
            "deep_suggestions": False,
            "weekly_summary": False,
            "family": True
        }
    },
}


# 对话额度、家庭席位以权益注册表（app/entitlements_registry.json）为准：以前这里写「无限对话」，
# 实际执行的是注册表的每天 200 条（app/services/chat_quota.py）。
from app.entitlements import daily_chat_limit_for_plan, family_seats_for_plan, registry_tier_for_plan

for _plan_id, _plan in SUBSCRIPTION_PLANS.items():
    _plan["entitlement_tier"] = registry_tier_for_plan(_plan_id)
    _plan["daily_chat_limit"] = daily_chat_limit_for_plan(_plan_id)
    _plan["features"]["unlimited_chat"] = _plan["daily_chat_limit"] == -1
    if _plan["features"].get("family"):
        _plan["family_seats"] = family_seats_for_plan(_plan_id)


# ============ 产品 SKU（金额用分存储） ============

SUBSCRIPTION_PRODUCTS = [
    # ----- 养心版 -----
    {
        "product_id": "yangxin_monthly",
        "name": "养心版·月付",
        "tier": "yangxin",
        "price_cents": 2900,
        "currency": "CNY",
        "duration_days": 30,
        "platform": "alipay",
        "features": SUBSCRIPTION_PLANS["yangxin"]["features"],
        "status": "active",
    },
    {
        "product_id": "yangxin_yearly",
        "name": "养心版·年付",
        "tier": "yangxin",
        "price_cents": 19900,
        "currency": "CNY",
        "duration_days": 365,
        "platform": "alipay",
        "features": SUBSCRIPTION_PLANS["yangxin"]["features"],
        "status": "active",
    },
    {
        "product_id": "yangxin_apple_monthly",
        "name": "养心版·月付",
        "tier": "yangxin",
        "price_cents": 2900,
        "currency": "CNY",
        "duration_days": 30,
        "platform": "apple",
        "features": SUBSCRIPTION_PLANS["yangxin"]["features"],
        "status": "active",
    },
    {
        "product_id": "yangxin_apple_yearly",
        "name": "养心版·年付",
        "tier": "yangxin",
        "price_cents": 19900,
        "currency": "CNY",
        "duration_days": 365,
        "platform": "apple",
        "features": SUBSCRIPTION_PLANS["yangxin"]["features"],
        "status": "active",
    },
    # ----- 颐养版 -----
    {
        "product_id": "yiyang_monthly",
        "name": "颐养版·月付",
        "tier": "yiyang",
        "price_cents": 5900,
        "currency": "CNY",
        "duration_days": 30,
        "platform": "alipay",
        "features": SUBSCRIPTION_PLANS["yiyang"]["features"],
        "status": "active",
    },
    {
        "product_id": "yiyang_yearly",
        "name": "颐养版·年付",
        "tier": "yiyang",
        "price_cents": 39900,
        "currency": "CNY",
        "duration_days": 365,
        "platform": "alipay",
        "features": SUBSCRIPTION_PLANS["yiyang"]["features"],
        "status": "active",
    },
    {
        "product_id": "yiyang_apple_monthly",
        "name": "颐养版·月付",
        "tier": "yiyang",
        "price_cents": 5900,
        "currency": "CNY",
        "duration_days": 30,
        "platform": "apple",
        "features": SUBSCRIPTION_PLANS["yiyang"]["features"],
        "status": "active",
    },
    {
        "product_id": "yiyang_apple_yearly",
        "name": "颐养版·年付",
        "tier": "yiyang",
        "price_cents": 39900,
        "currency": "CNY",
        "duration_days": 365,
        "platform": "apple",
        "features": SUBSCRIPTION_PLANS["yiyang"]["features"],
        "status": "active",
    },
    # ----- 家和版 -----
    {
        "product_id": "jiahe_monthly",
        "name": "家和版·月付",
        "tier": "jiahe",
        "price_cents": 9900,
        "currency": "CNY",
        "duration_days": 30,
        "platform": "alipay",
        "family_seats": SUBSCRIPTION_PLANS["jiahe"]["family_seats"],
        "features": SUBSCRIPTION_PLANS["jiahe"]["features"],
        "status": "active",
    },
    {
        "product_id": "jiahe_yearly",
        "name": "家和版·年付",
        "tier": "jiahe",
        "price_cents": 69900,
        "currency": "CNY",
        "duration_days": 365,
        "platform": "alipay",
        "family_seats": SUBSCRIPTION_PLANS["jiahe"]["family_seats"],
        "features": SUBSCRIPTION_PLANS["jiahe"]["features"],
        "status": "active",
    },
    {
        "product_id": "jiahe_apple_monthly",
        "name": "家和版·月付",
        "tier": "jiahe",
        "price_cents": 9900,
        "currency": "CNY",
        "duration_days": 30,
        "platform": "apple",
        "family_seats": SUBSCRIPTION_PLANS["jiahe"]["family_seats"],
        "features": SUBSCRIPTION_PLANS["jiahe"]["features"],
        "status": "active",
    },
    {
        "product_id": "jiahe_apple_yearly",
        "name": "家和版·年付",
        "tier": "jiahe",
        "price_cents": 69900,
        "currency": "CNY",
        "duration_days": 365,
        "platform": "apple",
        "family_seats": SUBSCRIPTION_PLANS["jiahe"]["family_seats"],
        "features": SUBSCRIPTION_PLANS["jiahe"]["features"],
        "status": "active",
    },
]

# 0S3 定价（2026-10-15）：只卖年付「内容订阅 ¥399」「会员 ¥888」；陪伴档不在售。
# 上面的养心 / 颐养 / 家和旧 SKU 全部停售（status=legacy）：不再列出、不能下单，
# 但已购用户的权益映射（注册表 product_tier_map、_product_id_to_plan）保留不变。
for _legacy in SUBSCRIPTION_PRODUCTS:
    _legacy["status"] = "legacy"

for _pid, _tier, _name, _cents in (
    ("content_yearly", "yangxin", "内容订阅·年付", 39900),
    ("member_yearly", "yiyang", "会员·年付", 88800),
):
    for _platform, _id in (("alipay", _pid), ("apple", _pid.replace("_yearly", "_apple_yearly"))):
        SUBSCRIPTION_PRODUCTS.append({
            "product_id": _id,
            "name": _name,
            "tier": _tier,
            "price_cents": _cents,
            "currency": "CNY",
            "duration_days": 365,
            "platform": _platform,
            "features": SUBSCRIPTION_PLANS[_tier]["features"],
            "status": "active",
        })

SUBSCRIPTION_PRODUCTS.extend(
    [{**product, "platform": "wechat"} for product in list(SUBSCRIPTION_PRODUCTS)
     if product["platform"] == "alipay"]
)


# ============ In-memory storage (生产环境用数据库) ============

subscriptions: Dict[str, dict] = {}
purchase_history: Dict[str, list] = {}
payment_orders: Dict[str, dict] = {}
usage_stats: Dict[str, dict] = {}
audit_log: List[dict] = []
# 家庭席位: {user_id: {family_seats: 2, used_seats: 1, members: [{"name": "xxx", "user_id": "xxx"}]}}
family_seats: Dict[str, dict] = {}


# ============ Models ============

class SubscriptionStatus(BaseModel):
    plan: str
    status: str
    expires_at: Optional[str]
    features: dict
    auto_renew: bool = False


class SubscribeRequest(BaseModel):
    plan: str
    receipt: Optional[str] = None
    platform: str = "ios"


class SubscriptionPlan(BaseModel):
    id: str
    name: str
    price: int
    period: Optional[str]
    period_name: Optional[str]
    features: dict
    description: Optional[str] = None


class AlipayOrderRequest(BaseModel):
    plan: str
    user_id: str


class PaymentVerifyRequest(BaseModel):
    order_id: str
    trade_no: Optional[str] = None


class StripeCheckoutRequest(BaseModel):
    plan: str
    user_id: str
    success_url: str = "https://app.shunshi.com/payment/success"
    cancel_url: str = "https://app.shunshi.com/payment/cancel"


class StripeWebhookRequest(BaseModel):
    type: str
    data: Optional[dict] = None


class PurchaseRequest(BaseModel):
    """发起支付请求"""
    product_id: str = Field(..., description="产品 SKU")
    platform: str = Field("alipay", description="支付平台: alipay/apple/wechat")


class PurchaseVerifyRequest(BaseModel):
    """支付回调验签请求"""
    order_id: str = Field(..., description="订单号")
    platform: str = Field("alipay", description="支付平台")
    transaction_id: Optional[str] = Field(None, description="第三方交易号")
    trade_status: Optional[str] = Field(None, description="交易状态")
    total_amount: Optional[str] = Field(None, description="实际支付金额")
    sign: Optional[str] = Field(None, description="签名")
    sign_type: Optional[str] = Field(None, description="签名类型")


class RestorePurchaseRequest(BaseModel):
    """恢复购买请求"""
    platform: str = Field(..., description="平台: ios/android")
    receipt: Optional[str] = Field(None, description="购买凭证 (iOS base64 receipt)")
    transaction_id: Optional[str] = Field(None, description="交易号")
    purchase_token: Optional[str] = Field(None, description="购买令牌 (Android)")
    product_id: Optional[str] = Field(None, description="产品 ID")
    user_id: Optional[str] = Field(None, description="用户 ID (可选，优先使用 query)")


class ReceiptVerifyBody(BaseModel):
    platform: str = "ios"
    receipt_data: str = ""
    transaction_id: Optional[str] = None
    product_id: Optional[str] = None
    plan: Optional[str] = None
    user_id: Optional[str] = None


class CreateOrderRequest(BaseModel):
    """创建订单请求"""
    product_id: str = Field(..., description="产品 SKU ID")
    platform: str = Field("alipay", description="支付平台: alipay/apple/wechat")
    payment_scene: str = Field("native", description="微信支付场景: native 或 app")


class CancelOrderRequest(BaseModel):
    """取消订单请求"""
    order_id: str = Field(..., description="订单 ID")


class CheckExpiredRequest(BaseModel):
    """检查过期请求（定时任务调用）"""
    pass


# ============ 订单号生成 ============

def generate_order_no() -> str:
    """
    生成订单号: SHUNSHI-YYYYMMDD-XXXXXXXX
    格式: 前缀 + 日期 + 12位随机字符
    """
    now = datetime.now(timezone.utc)
    date_str = now.strftime("%Y%m%d")
    random_str = secrets.token_hex(6).upper()  # 12 hex chars
    return f"SHUNSHI-{date_str}-{random_str}"


# ============ 订阅状态机 (兼容旧版) ============

VALID_SUBSCRIPTION_TRANSITIONS = {
    "active": ["cancelled", "expired", "paused"],
    "cancelled": ["active"],
    "expired": ["active"],
    "paused": ["active", "cancelled"],
    "pending": ["active", "failed"],
    "failed": ["pending", "active"],
}


def transition_status(current: str, target: str) -> bool:
    """检查订阅状态转换是否合法"""
    allowed = VALID_SUBSCRIPTION_TRANSITIONS.get(current, [])
    return target in allowed


# ============ 家庭席位管理 ============

def _init_family_seats(user_id: str, tier: str, order_id: str = None):
    """
    初始化家庭席位。
    仅 jiahe 版有家庭席位（数量取权益注册表），其他版本无家庭席位。
    """
    if tier == "jiahe":
        family_seats[user_id] = {
            "family_seats": SUBSCRIPTION_PLANS["jiahe"]["family_seats"],
            "used_seats": 0,
            "members": [],
            "order_id": order_id,
            "created_at": datetime.now(timezone.utc).isoformat(),
        }
        logger.info(f"[FamilySeats] 初始化家庭席位: user={user_id}, seats={SUBSCRIPTION_PLANS['jiahe']['family_seats']}")
    else:
        # 非家和版，清除家庭席位
        if user_id in family_seats:
            del family_seats[user_id]


def get_family_seats_info(user_id: str) -> dict:
    """获取用户家庭席位信息"""
    if user_id not in family_seats:
        return {"family_seats": 0, "used_seats": 0, "available": 0, "members": []}
    info = family_seats[user_id]
    return {
        "family_seats": info["family_seats"],
        "used_seats": info["used_seats"],
        "available": info["family_seats"] - info["used_seats"],
        "members": info["members"],
    }


def bind_family_member(owner_id: str, member_name: str, member_user_id: str = None) -> dict:
    """
    绑定家庭席位。
    不能超额分配。
    """
    if owner_id not in family_seats:
        raise HTTPException(status_code=400, detail="该用户没有家庭席位")

    info = family_seats[owner_id]
    if info["used_seats"] >= info["family_seats"]:
        raise HTTPException(status_code=400, detail="家庭席位已满，无法添加新成员")

    member = {"name": member_name, "user_id": member_user_id, "bound_at": datetime.now(timezone.utc).isoformat()}
    info["members"].append(member)
    info["used_seats"] += 1

    _write_audit_log("family_member_bound", owner_id, {
        "member_name": member_name,
        "member_user_id": member_user_id,
        "used_seats": info["used_seats"],
        "total_seats": info["family_seats"],
    })

    logger.info(f"[FamilySeats] 绑定成员: owner={owner_id}, member={member_name}, used={info['used_seats']}/{info['family_seats']}")
    return get_family_seats_info(owner_id)


def unbind_family_member(owner_id: str, member_user_id: str = None, member_index: int = None) -> dict:
    """
    解绑家庭席位，释放额度。
    """
    if owner_id not in family_seats:
        raise HTTPException(status_code=400, detail="该用户没有家庭席位")

    info = family_seats[owner_id]
    removed = False

    if member_index is not None and 0 <= member_index < len(info["members"]):
        removed_member = info["members"].pop(member_index)
        removed = True
    elif member_user_id:
        for i, m in enumerate(info["members"]):
            if m.get("user_id") == member_user_id:
                info["members"].pop(i)
                removed = True
                break

    if removed:
        info["used_seats"] = max(0, info["used_seats"] - 1)
        _write_audit_log("family_member_unbound", owner_id, {
            "member_user_id": member_user_id,
            "used_seats": info["used_seats"],
        })
        logger.info(f"[FamilySeats] 解绑成员: owner={owner_id}, used={info['used_seats']}/{info['family_seats']}")

    return get_family_seats_info(owner_id)


# ============ 权益中间件 ============

def _get_user_id_from_request(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(_bearer_scheme)
) -> str:
    """从请求中提取 user_id（用于权益检查）"""
    if not credentials:
        return None

    token = credentials.credentials

    try:
        import jwt
        JWT_SECRET = os.getenv("JWT_SECRET")
        if not JWT_SECRET:
            raise RuntimeError("JWT_SECRET 环境变量未设置")
        payload = jwt.decode(token, JWT_SECRET, algorithms=["HS256"])
        if payload.get("type") == "access":
            return payload.get("sub")
    except Exception:
        pass

    from app.database.db import get_db
    db = get_db()
    row = db.execute(
        text("SELECT user_id FROM auth_tokens WHERE token = ?"), (token,)
    ).fetchone()
    return row["user_id"] if row else None


async def require_tier(
    min_tier: str = "free",
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(_bearer_scheme),
) -> dict:
    """
    权益检查依赖函数 — 检查用户当前订阅层级是否满足要求

    层级: free < yangxin < yiyang < jiahe
    """
    if min_tier not in TIER_ORDER:
        raise HTTPException(status_code=500, detail=f"无效的层级: {min_tier}")

    user_id = None
    token = None
    if credentials:
        token = credentials.credentials

    if token:
        try:
            import jwt as _jwt
            _secret = os.getenv("JWT_SECRET")
            if not _secret:
                raise RuntimeError("JWT_SECRET 环境变量未设置")
            payload = _jwt.decode(token, _secret, algorithms=["HS256"])
            if payload.get("type") == "access":
                user_id = payload.get("sub")
        except Exception:
            pass

    if not user_id and token:
        from app.database.db import get_db
        db = get_db()
        row = db.execute(
            text("SELECT user_id FROM auth_tokens WHERE token = ?"), (token,)
        ).fetchone()
        user_id = row["user_id"] if row else None

    if not user_id:
        if TIER_ORDER.get("free", 0) < TIER_ORDER[min_tier]:
            raise HTTPException(
                status_code=403,
                detail=f"需要 {min_tier} 及以上会员",
                headers={"X-Required-Tier": min_tier, "X-Current-Tier": "free"},
            )
        return {"id": None, "tier": "free", "status": "active"}

    sub = _get_user_subscription_lazy(user_id)
    current_tier = sub.get("plan", "free")

    if TIER_ORDER.get(current_tier, 0) < TIER_ORDER[min_tier]:
        raise HTTPException(
            status_code=403,
            detail=f"需要 {min_tier} 及以上会员，当前为 {current_tier}",
            headers={"X-Required-Tier": min_tier, "X-Current-Tier": current_tier},
        )

    return {"id": user_id, "tier": current_tier, "status": sub.get("status", "active")}


def _get_user_subscription_lazy(user_id: str) -> dict:
    """
    获取用户订阅状态（带过期回退的 lazy check）——先读 Entitlement 唯一事实来源
    """
    ent = _entitled(user_id)
    if ent:
        return {"plan": ent[0], "status": "active",
                "expires_at": datetime.fromtimestamp(ent[1], timezone.utc).isoformat() if ent[1] else None}
    if user_id not in subscriptions:
        return {"plan": "free", "status": "active", "expires_at": None}

    sub = subscriptions[user_id]
    plan = sub.get("plan", "free")

    if sub.get("expires_at") and sub.get("status") == "active":
        expires = datetime.fromisoformat(sub["expires_at"])
        if expires < datetime.now(timezone.utc):
            sub["status"] = "expired"
            sub["plan"] = "free"
            sub["features"] = SUBSCRIPTION_PLANS["free"]["features"]
            logger.info(f"[Subscription] Lazy 过期降级: user={user_id}, expired_at={sub['expires_at']}")
            _notify_subscription_expired(user_id, plan)
            return {"plan": "free", "status": "expired", "expires_at": sub["expires_at"]}

    return sub


def _notify_subscription_expired(user_id: str, old_plan: str):
    """通知用户订阅已过期（写入通知表）"""
    db = None
    try:
        from app.database.db import get_db
        db = get_db()
        if os.environ.get("APP_ENV") == "testing":
            db.execute("PRAGMA busy_timeout=250")
        now = datetime.now(timezone.utc).isoformat()

        try:
            db.execute("SELECT 1 FROM notifications LIMIT 1")
        except Exception:
            db.execute("""
                CREATE TABLE IF NOT EXISTS notifications (
                    id TEXT PRIMARY KEY,
                    user_id TEXT NOT NULL,
                    type TEXT NOT NULL,
                    title TEXT NOT NULL,
                    body TEXT,
                    data TEXT DEFAULT '{}',
                    is_read INTEGER DEFAULT 0,
                    sent_at TEXT DEFAULT (datetime('now')),
                    read_at TEXT
                )
            """)
            db.commit()

        db.execute("""
            INSERT INTO notifications (id, user_id, type, title, body, data, sent_at)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """, (
            f"notif_{uuid.uuid4().hex[:12]}",
            user_id,
            "subscription_expired",
            "订阅已过期",
            f"您的{SUBSCRIPTION_PLANS.get(old_plan, {}).get('name', old_plan)}订阅已过期，已自动降为免费版",
            json.dumps({"old_plan": old_plan, "new_plan": "free"}),
            now,
        ))
        db.commit()
    except Exception as e:
        logger.warning(f"[Subscription] 通知失败: {e}")
    finally:
        from app.database.db import close_test_connection

        close_test_connection(db)


# ============ Helper Functions ============

def _entitled(user_id: str):
    try:
        from app.services.membership_status import entitlement_plan
        return entitlement_plan(user_id)
    except Exception:
        return None


def get_user_subscription(user_id: str) -> SubscriptionStatus:
    """获取用户订阅状态（兼容原有接口）——先读 Entitlement 唯一事实来源"""
    ent = _entitled(user_id)
    if ent and ent[0] in SUBSCRIPTION_PLANS:
        plan, exp = ent
        return SubscriptionStatus(
            plan=plan, status="active",
            expires_at=datetime.fromtimestamp(exp, timezone.utc).isoformat() if exp else None,
            features=SUBSCRIPTION_PLANS[plan]["features"], auto_renew=False,
        )
    if user_id not in subscriptions:
        return SubscriptionStatus(
            plan="free",
            status="active",
            expires_at=None,
            features=SUBSCRIPTION_PLANS["free"]["features"],
            auto_renew=False
        )

    sub = subscriptions[user_id]
    plan = sub.get("plan", "free")

    if sub.get("expires_at"):
        expires = datetime.fromisoformat(sub["expires_at"])
        if expires.tzinfo is None:
            expires = expires.replace(tzinfo=timezone.utc)
        if expires < datetime.now(timezone.utc):
            return SubscriptionStatus(
                plan="free",
                status="expired",
                expires_at=sub["expires_at"],
                features=SUBSCRIPTION_PLANS["free"]["features"],
                auto_renew=False
            )

    return SubscriptionStatus(
        plan=plan,
        status=sub.get("status", "active"),
        expires_at=sub.get("expires_at"),
        features=SUBSCRIPTION_PLANS.get(plan, SUBSCRIPTION_PLANS["free"])["features"],
        auto_renew=sub.get("auto_renew", False)
    )


def _persist_payment_order(order: dict) -> None:
    from app.database.db import get_db

    db = get_db()
    _ensure_payment_orders_table(db)
    db.execute(
        """INSERT OR REPLACE INTO payment_orders
           (id, order_no, user_id, product_id, tier, platform, amount_cents,
            currency, status, created_at, expires_at, transaction_id,
            payment_method, paid_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            order["id"], order["order_no"], order["user_id"],
            order["product_id"], order["tier"], order["platform"],
            order["amount_cents"], order["currency"], order["status"],
            order["created_at"], order["expires_at"],
            order.get("transaction_id"), order.get("payment_method"),
            order.get("paid_at"),
        ),
    )
    db.commit()


def _transition_pending_order(order: dict, target: str, transaction_id=None, paid_at=None) -> None:
    """Persist one terminal transition before updating the process cache."""
    from app.database.db import get_db
    db = get_db()
    try:
        result = db.execute(
            """UPDATE payment_orders SET status=?, transaction_id=?, paid_at=?
               WHERE id=? AND user_id=? AND status='pending'
               AND (? IS NULL OR NOT EXISTS (
                 SELECT 1 FROM payment_orders other WHERE other.transaction_id=? AND other.id<>?
               ))""",
            (target, transaction_id, paid_at, order["id"], order["user_id"],
             transaction_id, transaction_id, order["id"]),
        )
        if result.rowcount != 1:
            db.rollback()
            raise HTTPException(status_code=409, detail="订单状态已变化或交易号已使用，请刷新订单")
        db.commit()
    except HTTPException:
        raise
    except Exception:
        db.rollback()
        raise HTTPException(status_code=503, detail="订单服务暂不可用，请稍后重试") from None
    order.update(status=target, transaction_id=transaction_id, paid_at=paid_at)


def _get_payment_order(order_id: str) -> Optional[dict]:
    order = payment_orders.get(order_id)
    if order:
        return order
    from app.database.db import get_db

    db = get_db()
    _ensure_payment_orders_table(db)
    row = db.execute(
        "SELECT * FROM payment_orders WHERE id = ?", (order_id,)
    ).fetchone()
    if not row:
        return None
    restored = dict(row)
    payment_orders[order_id] = restored
    return restored


def _ensure_payment_orders_table(db) -> None:
    db.execute(
        """CREATE TABLE IF NOT EXISTS payment_orders (
            id TEXT PRIMARY KEY,
            order_no TEXT NOT NULL UNIQUE,
            user_id TEXT NOT NULL,
            product_id TEXT NOT NULL,
            tier TEXT NOT NULL,
            platform TEXT NOT NULL,
            amount_cents INTEGER NOT NULL,
            currency TEXT NOT NULL DEFAULT 'CNY',
            status TEXT NOT NULL DEFAULT 'pending',
            created_at TEXT NOT NULL,
            expires_at TEXT NOT NULL,
            transaction_id TEXT,
            payment_method TEXT,
            paid_at TEXT
        )"""
    )


def check_subscription_valid(user_id: str) -> dict:
    """检查订阅是否有效（中间件可调用）"""
    sub = get_user_subscription(user_id)
    return {
        "valid": sub.status == "active" and sub.plan != "free",
        "plan": sub.plan,
        "status": sub.status,
        "expires_at": sub.expires_at,
    }


def record_usage(user_id: str, usage_type: str, amount: int = 1):
    """记录使用量"""
    if user_id not in usage_stats:
        usage_stats[user_id] = {
            "chat_count": 0,
            "api_calls": 0,
            "feature_uses": {},
            "period_start": datetime.now(timezone.utc).isoformat(),
        }

    if usage_type == "chat":
        usage_stats[user_id]["chat_count"] += amount
    elif usage_type == "api_call":
        usage_stats[user_id]["api_calls"] += amount
    else:
        current = usage_stats[user_id]["feature_uses"].get(usage_type, 0)
        usage_stats[user_id]["feature_uses"][usage_type] = current + amount


def _write_audit_log(action: str, user_id: str, details: dict):
    """写入支付审计日志"""
    entry = {
        "id": f"audit_{uuid.uuid4().hex[:12]}",
        "action": action,
        "user_id": user_id,
        "details": details,
        "created_at": datetime.now(timezone.utc).isoformat(),
    }
    audit_log.append(entry)
    logger.info(f"[Audit] {action}: user={user_id}, details={json.dumps(details, ensure_ascii=False)}")


# ============ 过期回退（定时任务） ============

async def _async_send_alert(event):
    """异步发送告警（用于非async上下文）"""
    try:
        from app.alerts import alert_sender
        await alert_sender.send(event)
    except Exception:
        pass

def check_expired_subscriptions() -> List[dict]:
    """检查所有已过期订阅（定时任务可调用）"""
    expired = []
    now = datetime.now(timezone.utc)

    for user_id, sub in subscriptions.items():
        if sub.get("expires_at"):
            expires = datetime.fromisoformat(sub["expires_at"])
            if expires < now and sub.get("status") == "active":
                expired.append({
                    "user_id": user_id,
                    "plan": sub.get("plan"),
                    "expired_at": sub["expires_at"],
                })

    return expired


def expire_subscription(user_id: str):
    """执行单个用户过期回退"""
    if user_id not in subscriptions:
        return

    sub = subscriptions[user_id]
    old_plan = sub.get("plan", "free")

    sub["status"] = "expired"
    sub["plan"] = "free"
    sub["features"] = SUBSCRIPTION_PLANS["free"]["features"]

    logger.info(f"[Subscription] 订阅过期降级: user={user_id}, old_plan={old_plan}")
    _notify_subscription_expired(user_id, old_plan)

    # 发送过期告警（同步记录，不阻塞）
    try:
        from app.alerts import AlertRules
        from app.alerts.store import alert_store as _alert_store
        event = AlertRules.subscription_expired_unexpected(user_id, old_plan)
        _alert_store.record(event, sent=False, channel="deferred")
        # 异步发送告警（非阻塞）
        import asyncio
        try:
            loop = asyncio.get_running_loop()
            loop.create_task(_async_send_alert(event))
        except RuntimeError:
            pass
    except Exception as alert_err:
        logger.warning(f"[Alert] 订阅过期告警发送异常: {alert_err}")

    # 家和版: 通知家庭主账号
    if old_plan == "jiahe" and user_id in family_seats:
        logger.info(f"[FamilySeats] 家和版过期: owner={user_id}, 通知家庭主账号")

    _write_audit_log("subscription_expired", user_id, {
        "old_plan": old_plan,
        "new_plan": "free",
    })


# ============ 支付签名验证 ============

import base64
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding as crypto_padding
from sqlalchemy import text


def _verify_alipay_sign(params: dict, sign: str, public_key_pem: str) -> bool:
    """支付宝 RSA2 (SHA256withRSA) 验签"""
    try:
        # 过滤 sign/sign_type，按 key 排序拼接字符串
        filtered = {k: v for k, v in params.items() if k not in ("sign", "sign_type") and v is not None}
        content = "&".join(f"{k}={v}" for k, v in sorted(filtered.items()))
        
        key_bytes = public_key_pem.encode("utf-8")
        if b"BEGIN PUBLIC KEY" not in key_bytes:
            # 如果是原始 base64 公钥，包装成 PEM 格式
            wrapped = "-----BEGIN PUBLIC KEY-----\n"
            for i in range(0, len(public_key_pem), 64):
                wrapped += public_key_pem[i:i+64] + "\n"
            wrapped += "-----END PUBLIC KEY-----"
            key_bytes = wrapped.encode("utf-8")
        
        public_key = serialization.load_pem_public_key(key_bytes)
        signature = base64.b64decode(sign)
        public_key.verify(
            signature,
            content.encode("utf-8"),
            crypto_padding.PKCS1v15(),
            hashes.SHA256(),
        )
        return True
    except Exception as e:
        logger.warning(f"[Payment] 支付宝验签失败: {e}")
        return False


async def _verify_apple_receipt(transaction_id: str, receipt: str) -> bool:
    """Apple App Store 购买凭证验证"""
    import aiohttp
    try:
        # 生产环境用 verifyReceipt API (iOS 14 前) 或 App Store Server API (iOS 15+)
        # 简化实现：调用 Apple 验证服务
        verify_url = "https://buy.itunes.apple.com/verifyReceipt"
        async with aiohttp.ClientSession() as session:
            async with session.post(verify_url, json={
                "receipt-data": receipt,
                "password": os.getenv("APPLE_SHARED_SECRET", ""),
            }) as resp:
                data = await resp.json()
                status = data.get("status")
                if status == 21007:  # Sandbox receipt
                    verify_url = "https://sandbox.itunes.apple.com/verifyReceipt"
                    async with session.post(verify_url, json={
                        "receipt-data": receipt,
                        "password": os.getenv("APPLE_SHARED_SECRET", ""),
                    }) as resp2:
                        data = await resp2.json()
                        status = data.get("status")
                return status == 0
    except Exception as e:
        logger.warning(f"[Payment] Apple 验签失败: {e}")
        return False


async def _verify_google_purchase(package_name: str, product_id: str, purchase_token: str) -> bool:
    """No verified store transaction adapter is installed on this legacy path."""
    return False


async def _verify_payment_signature(request: PurchaseVerifyRequest, order: dict) -> bool:
    """
    验证支付签名。

    支持:
    - 支付宝: RSA2 公钥验签
    - Apple: receipt 验证
    - Google: purchase token 验证

    无签名时返回 False（生产环境不允许模拟支付）
    """
    
    if not request.sign:
        logger.error("[Payment] 缺少支付签名")
        return False

    platform = request.platform.lower()
    if platform != str(order.get("platform", "")).lower():
        return False
    if not request.transaction_id or not request.transaction_id.strip():
        return False
    # Legacy store verification does not bind receipt to SKU/account/environment.
    # Do not treat a successful receipt parse as proof of this purchase.
    if platform in ("apple", "google"):
        return False
    if platform == "alipay":
        if request.trade_status not in ("TRADE_SUCCESS", "TRADE_FINISHED"):
            return False
        try:
            amount = Decimal(request.total_amount or "")
            if not amount.is_finite() or amount <= 0 or amount * 100 != order["amount_cents"]:
                return False
        except (InvalidOperation, ValueError, TypeError):
            return False
    
    if platform == "alipay":
        public_key = os.getenv("ALIPAY_PUBLIC_KEY", "")
        if not public_key:
            logger.error("[Payment] 未配置 ALIPAY_PUBLIC_KEY")
            return False
        params = {
            "order_id": request.order_id,
            "transaction_id": request.transaction_id,
            "trade_status": request.trade_status,
            "total_amount": request.total_amount,
        }
        return _verify_alipay_sign(params, request.sign, public_key)
    
    elif platform == "apple":
        return await _verify_apple_receipt(request.transaction_id or "", request.sign)
    
    elif platform == "google":
        return await _verify_google_purchase(
            os.getenv("GOOGLE_PACKAGE_NAME", "com.shunshi.app"),
            order.get("product_id", ""),
            request.sign,
        )
    
    else:
        logger.warning(f"[Payment] 未知支付平台: {platform}")
        return False


# ============================================================
#                     API Endpoints
# ============================================================

# ---- 商品列表（含4级会员） ----

@router.get("/products", response_model=dict)
async def get_products(
    platform: Optional[str] = Query(None, description="筛选平台: alipay/apple"),
    user_id: Optional[str] = Query(None, description="可选；商品列表是公开信息，不需要登录"),
):
    """
    获取产品列表（含4级会员）
    - 返回所有可用 SKU
    - 可按平台筛选
    - 标记当前订阅
    - 金额用分存储，前端展示时除以100
    """
    current_sub = get_user_subscription(user_id or "")

    products = []
    for p in SUBSCRIPTION_PRODUCTS:
        if p["status"] != "active":
            continue
        if platform and p["platform"] != platform:
            continue

        yearly = p.get("duration_days", 0) >= 365
        products.append({
            "product_id": p["product_id"],
            "name": p["name"],
            "tier": p["tier"],
            "tier_name": SUBSCRIPTION_PLANS[p["tier"]]["name"],
            "period": "year" if yearly else "day",
            "period_name": "年" if yearly else f"{p.get('duration_days', 0)}天",
            "description": _get_plan_description(p["tier"]),
            **_plan_sale_fields(p["tier"]),
            "price_cents": p["price_cents"],
            "price_display": f"¥{p['price_cents'] / 100:.2f}",
            "currency": p["currency"],
            "duration_days": p["duration_days"],
            "platform": p["platform"],
            "family_seats": p.get("family_seats", 0),
            "features": p["features"],
            "is_current_tier": p["tier"] == current_sub.plan,
            "upgrade": TIER_ORDER.get(p["tier"], 0) > TIER_ORDER.get(current_sub.plan, 0),
        })

    return {
        "success": True,
        "data": {
            "current_tier": current_sub.plan,
            "tiers": [plan_id for plan_id in SUBSCRIPTION_PLANS if plan_id != "jiahe"],
            "products": products,
        }
    }


# ---- 创建订单 ----

@router.post("/create-order", response_model=dict)
async def create_order(
    request: CreateOrderRequest,
    user_id: str = Depends(_payment_user),
):
    """
    创建订单。
    1. 查找产品 SKU
    2. 验证是否允许购买
    3. 创建 pending 订单
    4. 返回支付参数
    """
    from app.services.payment_licence import paid_checkout_open, license_granted_from_env
    from app.services.pricing_approval import draft_purchase_blocked_message, paid_plan_purchasable
    if not paid_checkout_open(license_granted_from_env()):
        raise HTTPException(status_code=403, detail="经营许可未取得，收费入口关闭")
    matching_products = [
        product
        for product in SUBSCRIPTION_PRODUCTS
        if product["product_id"] == request.product_id
    ]
    if not matching_products:
        raise HTTPException(status_code=400, detail=f"产品不存在: {request.product_id}")

    product = next(
        (
            candidate
            for candidate in matching_products
            if candidate["platform"] == request.platform
        ),
        None,
    )
    if product is None:
        raise HTTPException(status_code=400, detail="商品与支付平台不匹配")
    if product.get("status") != "active":
        raise HTTPException(status_code=410, detail="该商品已停售，请选择内容订阅或会员年付")
    if not paid_plan_purchasable(product["tier"]):
        raise HTTPException(status_code=403, detail=draft_purchase_blocked_message())

    current_sub = get_user_subscription(user_id)
    new_tier = product["tier"]
    if TIER_ORDER.get(new_tier, 0) <= TIER_ORDER.get(current_sub.plan, 0):
        if (current_sub.plan == new_tier and current_sub.status == "active"
                and request.platform not in {"alipay", "wechat"}):
            raise HTTPException(status_code=400, detail="当前已是该等级会员，无需重复购买")

    alipay_result = None
    wechat_result = None
    if request.platform == "alipay":
        from app.services.alipay_service import alipay_service
        sku = {"jiahe_monthly": "family_monthly", "jiahe_yearly": "family_yearly"}.get(
            product["product_id"], product["product_id"]
        )
        try:
            alipay_result = alipay_service.create_order(product_sku=sku, user_id=user_id)
        except RuntimeError as exc:
            raise HTTPException(status_code=503, detail=str(exc)) from exc
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc
    elif request.platform == "wechat":
        from app.services.wechat_pay_service import wechat_pay_service
        try:
            wechat_result = await wechat_pay_service.create_order(
                product=product, user_id=user_id, payment_scene=request.payment_scene
            )
        except RuntimeError as exc:
            raise HTTPException(status_code=503, detail=str(exc)) from exc
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc

    now = datetime.now(timezone.utc)
    now_iso = now.isoformat()
    order_no = alipay_result.order_no if alipay_result else (
        wechat_result.order_no if wechat_result else generate_order_no()
    )
    order_id = str(uuid.uuid4())

    # 订单过期时间（30分钟）
    expires_at = (now + timedelta(minutes=30)).isoformat()

    payment_orders[order_id] = {
        "id": order_id,
        "order_no": order_no,
        "user_id": user_id,
        "product_id": product["product_id"],
        "tier": product["tier"],
        "platform": product["platform"],
        "amount_cents": product["price_cents"],
        "currency": product["currency"],
        "status": OrderStatus.PENDING.value,
        "created_at": now_iso,
        "expires_at": expires_at,
        "transaction_id": None,
        "payment_method": None,
        "paid_at": None,
    }
    _persist_payment_order(payment_orders[order_id])

    _write_audit_log("order_created", user_id, {
        "order_id": order_id,
        "order_no": order_no,
        "product_id": product["product_id"],
        "amount_cents": product["price_cents"],
        "platform": request.platform,
    })

    logger.info(f"[Order] 订单创建: {order_no}, product={product['product_id']}, amount={product['price_cents']}分")

    # 返回支付参数
    pay_params = {
        "order_id": order_id,
        "order_no": order_no,
        "amount_cents": product["price_cents"],
        "amount_display": f"¥{product['price_cents'] / 100:.2f}",
        "currency": product["currency"],
        "expires_in": 1800,
        "status": "pending",
    }

    if request.platform == "alipay":
        pay_params["pay_url"] = alipay_result.pay_url
    elif request.platform == "wechat":
        pay_params["payment_scene"] = wechat_result.payment_scene
        if wechat_result.pay_url:
            pay_params["pay_url"] = wechat_result.pay_url
        if wechat_result.app_pay_params:
            pay_params["app_pay_params"] = wechat_result.app_pay_params
    elif request.platform == "apple":
        pay_params["product_id"] = product["product_id"]

    return {
        "success": True,
        "data": pay_params,
    }


# ---- 验证支付回调 ----

@router.post("/verify-payment", response_model=dict)
async def verify_payment(request: PurchaseVerifyRequest):
    """
    支付回调验签。
    1. 验证签名（生产环境必须）
    2. 验证订单状态转换
    3. 更新订单为 paid
    4. 激活订阅
    5. 写审计日志
    """
    order = _get_payment_order(request.order_id)

    if not order:
        raise HTTPException(status_code=404, detail="订单不存在")

    # Authenticate callbacks before trusting status, including replay responses.
    verified = await _verify_payment_signature(request, order)
    if not verified:
        _write_audit_log("payment_verify_failed", order["user_id"], {
            "order_id": request.order_id, "reason": "signature or transaction validation failed",
        })
        # An attacker-controlled invalid callback must not poison a pending order.
        raise HTTPException(status_code=400, detail="签名验证失败")
    if order["status"] == OrderStatus.PAID.value:
        if order.get("transaction_id") != request.transaction_id:
            raise HTTPException(status_code=409, detail="订单交易号不一致")
        return {"success": True, "data": {
            "order_id": request.order_id, "order_no": order["order_no"],
            "status": "already_paid", "message": "订单已支付",
        }}
    if order["status"] != OrderStatus.PENDING.value:
        raise HTTPException(status_code=400, detail="当前订单状态不允许支付")

    # === 验证状态转换 ===
    if not transition_order(order["status"], OrderStatus.PAID.value):
        raise HTTPException(status_code=400, detail=f"非法状态转换: {order['status']} → paid")

    now = datetime.now(timezone.utc)
    now_iso = now.isoformat()

    # === 更新订单状态 ===
    _transition_pending_order(order, OrderStatus.PAID.value, request.transaction_id, now_iso)

    # === 激活订阅 ===
    tier = order["tier"]
    product_info = SUBSCRIPTION_PLANS.get(tier, SUBSCRIPTION_PLANS["free"])

    # 查找产品获取 duration
    duration_days = 30
    for p in SUBSCRIPTION_PRODUCTS:
        if p["product_id"] == order["product_id"]:
            duration_days = p["duration_days"]
            break

    expires_at = (now + timedelta(days=duration_days)).isoformat()

    subscriptions[order["user_id"]] = {
        "plan": tier,
        "status": "active",
        "expires_at": expires_at,
        "auto_renew": True,
        "platform": order["platform"],
        "order_id": order["id"],
        "order_no": order["order_no"],
        "activated_at": now_iso,
        "features": product_info["features"],
    }

    # 初始化家庭席位
    _init_family_seats(order["user_id"], tier, order["id"])

    # 记录购买历史
    if order["user_id"] not in purchase_history:
        purchase_history[order["user_id"]] = []
    purchase_history[order["user_id"]].append({
        "plan": tier,
        "price_cents": order["amount_cents"],
        "platform": order["platform"],
        "order_id": order["id"],
        "order_no": order["order_no"],
        "trade_no": order["transaction_id"],
        "subscribed_at": now_iso,
    })

    _write_audit_log("payment_verified", order["user_id"], {
        "order_id": request.order_id,
        "order_no": order["order_no"],
        "tier": tier,
        "amount_cents": order["amount_cents"],
        "transaction_id": order["transaction_id"],
    })

    logger.info(f"[Payment] 支付验证通过: {order['order_no']}, tier={tier}")

    return {
        "success": True,
        "data": {
            "order_id": order["id"],
            "order_no": order["order_no"],
            "transaction_id": order["transaction_id"],
            "plan": tier,
            "status": "paid",
            "subscription": {
                "plan": tier,
                "expires_at": expires_at,
                "status": "active",
                "features": product_info["features"],
            }
        }
    }


# ---- 取消订单 ----

@router.post("/cancel-order", response_model=dict)
async def cancel_order(request: CancelOrderRequest, user_id: str = Depends(current_user)):
    """取消订单（pending → cancelled）"""
    order = _get_payment_order(request.order_id)
    if not order or order.get("user_id") != user_id:
        raise HTTPException(status_code=404, detail="订单不存在")

    if not transition_order(order["status"], OrderStatus.CANCELLED.value):
        raise HTTPException(
            status_code=400,
            detail=f"无法从 {order['status']} 状态取消订单"
        )

    _transition_pending_order(order, OrderStatus.CANCELLED.value)

    _write_audit_log("order_cancelled", order["user_id"], {
        "order_id": request.order_id,
        "order_no": order["order_no"],
        "previous_status": "pending",
    })

    return {
        "success": True,
        "data": {
            "order_id": order["id"],
            "order_no": order["order_no"],
            "status": "cancelled",
        }
    }


# ============ 产品 ID → 计划映射 ============

def _product_id_to_plan(product_id: str) -> Optional[str]:
    """
    将 Apple/Google 产品 ID 映射到订阅计划。

    Args:
        product_id: 如 "com.shunshi.yiyang.yearly"

    Returns:
        计划 ID (yangxin/yiyang/jiahe)，无法识别时返回 None
    """
    if not product_id:
        return None

    aliases = {
        f"com.shunshi.{name}.{period}": tier
        for name, tier in (("yangxin", "yangxin"), ("yiyang", "yiyang"), ("jiahe", "jiahe"), ("family", "jiahe"),
                           ("content", "yangxin"), ("member", "yiyang"))
        for period in ("monthly", "yearly")
    }
    if product_id in aliases:
        return aliases[product_id]

    # 后端内部产品 ID 映射
    for p in SUBSCRIPTION_PRODUCTS:
        if p["product_id"] == product_id:
            return p["tier"]

    return None


@router.get("/store-account", response_model=dict)
async def store_account(user_id: str = Depends(current_user)):
    """Return the authenticated account's opaque iOS purchase association UUID."""
    from app.services.store_restore import ios_account_token
    return {"success": True, "data": {"app_account_token": ios_account_token(user_id)}}


# ---- 恢复购买 ----

@router.post("/restore", response_model=dict)
async def restore_purchase(
    request: RestorePurchaseRequest,
    user_id: str = Depends(_payment_user),
    session: Session = Depends(get_session),
):
    """
    恢复购买（增强版）

    流程:
    1. 接收平台 transaction_id / receipt / purchase_token
    2. 调用平台 API 验证交易有效性
       - iOS: verify_apple_receipt()
       - Android: verify_google_purchase()
    3. 如果有效且未过期，恢复会员权益
    4. 如果已过期，告知用户
    5. 幂等操作：重复调用不影响结果

    请求体:
    {
        "platform": "ios" | "android",
        "transaction_id": "xxx",
        "receipt": "base64..." (iOS),
        "purchase_token": "xxx" (Android),
        "product_id": "xxx" (可选),
        "user_id": "xxx" (可选)
    }
    """
    effective_user_id = user_id
    now = datetime.now(timezone.utc)

    # ── 平台验证 ──
    verify_result = None

    if request.platform == "ios":
        if not request.receipt:
            # 缺少凭证时不授予权益
            logger.info(f"[Restore] iOS 恢复购买: 无 receipt，需要平台凭证 user={effective_user_id}")
        else:
            try:
                from app.services.apple_receipt import verify_apple_receipt
                verify_result = await verify_apple_receipt(
                    receipt_data=request.receipt,
                    transaction_id=request.transaction_id,
                )
            except Exception as e:
                logger.error(f"[Restore] Apple 验证异常: {e}")
                verify_result = {"valid": False, "error": f"验证异常: {str(e)}"}

    elif request.platform == "android":
        if not request.purchase_token:
            logger.info(f"[Restore] Android 恢复购买: 无 purchase_token，需要平台凭证 user={effective_user_id}")
        else:
            try:
                from app.services.google_purchase import verify_google_purchase
                verify_result = await verify_google_purchase(
                    package_name="com.shunshi.app",
                    product_id=request.product_id or "unknown",
                    purchase_token=request.purchase_token,
                    is_subscription=True,
                )
            except Exception as e:
                logger.error(f"[Restore] Google 验证异常: {e}")
                verify_result = {"valid": False, "error": f"验证异常: {str(e)}"}
    else:
        raise HTTPException(status_code=400, detail=f"不支持的平台: {request.platform}")

    # ── 处理验证结果 ──
    if verify_result and not verify_result.get("valid"):
        error_msg = verify_result.get("error", "验证失败")
        # 检查是否过期
        if "过期" in error_msg:
            return {
                "success": False,
                "code": "expired",
                "message": "订阅已过期，请重新订阅",
            }
        return {
            "success": False,
            "code": "verify_failed",
            "message": f"验证失败: {error_msg}",
        }

    if not verify_result or verify_result.get("valid") is not True:
        return {"success": False, "code": "verification_required", "message": "请提供平台购买凭证，不能仅凭本地历史恢复会员"}

    product_id = verify_result.get("product_id", "")
    plan_id = _product_id_to_plan(product_id)
    if plan_id not in SUBSCRIPTION_PLANS or plan_id == "free":
        return {"success": False, "code": "unknown_product", "message": "购买凭证中的商品未登记，请核对"}
    plan = SUBSCRIPTION_PLANS[plan_id]
    txn_id = verify_result.get("transaction_id") if request.platform == "ios" else verify_result.get("order_id")
    if not isinstance(txn_id, str) or not txn_id.strip():
        return {"success": False, "code": "verify_failed", "message": "平台验证结果缺少交易编号"}

    raw_expiry = verify_result.get("expires_at_ms" if request.platform == "ios" else "expiry_time_ms")
    try:
        if isinstance(raw_expiry, bool) or raw_expiry is None:
            raise ValueError("missing expiry")
        expiry_ms = Decimal(str(raw_expiry))
        if not expiry_ms.is_finite() or expiry_ms != expiry_ms.to_integral_value():
            raise ValueError("invalid expiry")
        expiry = datetime.fromtimestamp(int(expiry_ms) / 1000, tz=timezone.utc)
    except (ValueError, TypeError, OverflowError, OSError, InvalidOperation):
        return {"success": False, "code": "verify_failed", "message": "平台验证结果缺少有效的订阅到期时间"}
    if expiry <= now:
        return {"success": False, "code": "expired", "message": "订阅已过期，请重新订阅"}
    expires_at = expiry.isoformat()

    # ── 激活订阅 ──
    auto_renew = True
    if verify_result and verify_result.get("valid"):
        auto_renew = bool(verify_result.get("auto_renew" if request.platform == "ios" else "auto_renewing", False))

    # 收据 hash（不存储明文）
    receipt_hash = None
    if request.receipt:
        import hashlib
        receipt_hash = hashlib.sha256(request.receipt.encode()).hexdigest()[:32]

    from app.services.store_restore import persist_restore
    chain_id = (verify_result.get("original_transaction_id") or txn_id) if request.platform == "ios" else request.purchase_token
    already_restored = persist_restore(session, user_id=effective_user_id, store=request.platform,
        transaction_id=txn_id, chain_id=chain_id, product_id=product_id, plan=plan_id,
        expires_at=expiry, auto_renew=auto_renew, receipt_hash=receipt_hash,
        verified_account_token=verify_result.get("app_account_token") if request.platform == "ios" else None)

    subscriptions[effective_user_id] = {
        "plan": plan_id,
        "status": "active",
        "expires_at": expires_at,
        "auto_renew": auto_renew,
        "platform": request.platform,
        "restored": True,
        "restored_at": now.isoformat(),
        "transaction_id": txn_id,
        "receipt_hash": receipt_hash,
        "verified": verify_result is not None,
        "features": plan["features"],
    }

    # 初始化家庭席位
    if plan_id != "jiahe" or effective_user_id not in family_seats:
        _init_family_seats(effective_user_id, plan_id)

    # 记录购买历史
    if effective_user_id not in purchase_history:
        purchase_history[effective_user_id] = []
    purchase_history[effective_user_id] = [item for item in purchase_history[effective_user_id]
        if not (item.get("platform") == f"iap_{request.platform}" and item.get("transaction_id") == txn_id)]
    purchase_history[effective_user_id].append({
        "plan": plan_id,
        "platform": f"iap_{request.platform}",
        "transaction_id": txn_id,
        "source": "restore",
        "receipt_hash": receipt_hash,
        "restored_at": now.isoformat(),
    })

    _write_audit_log("purchase_restored", effective_user_id, {
        "plan": plan_id,
        "platform": request.platform,
        "transaction_id": txn_id,
        "receipt_hash": receipt_hash,
        "verified": verify_result is not None,
    })

    logger.info(
        f"[Restore] 购买已恢复: user={effective_user_id}, "
        f"plan={plan_id}, platform={request.platform}, "
        f"verified={verify_result is not None}"
    )

    return {
        "success": True,
        "code": "already_restored" if already_restored else "restored",
        "data": {
            "plan": plan_id,
            "plan_name": plan.get("name", plan_id),
            "expires_at": expires_at,
            "auto_renew": auto_renew,
            "features": plan["features"],
            "message": "订阅已恢复",
        }
    }


# ---- 当前订阅状态 ----

@router.get("/status", response_model=dict)
async def get_subscription_status(user_id: str = Depends(_payment_user), session: Session = Depends(get_session)):
    from app.services.store_restore import hydrate_restore
    hydrate_restore(session, user_id)
    """获取当前订阅状态"""
    sub = get_user_subscription(user_id)
    from app.services.family_seats import seats_info as read_seats
    seats_info = read_seats(session, user_id)

    return {
        "success": True,
        "data": {
            "plan": sub.plan,
            "plan_name": SUBSCRIPTION_PLANS.get(sub.plan, {}).get("name", "免费版"),
            "status": sub.status,
            "expires_at": sub.expires_at,
            "features": sub.features,
            "auto_renew": sub.auto_renew,
            "family_seats": seats_info if sub.plan == "jiahe" else None,
        }
    }


# ---- 检查过期（定时任务） ----

@router.post("/check-expired", response_model=dict)
async def check_expired_api():
    """
    检查过期订阅（定时任务调用）。
    1. 查询所有 status=active 且 end_at < now 的订阅
    2. 更新 status → expired
    3. 用户权益回退到 free
    4. 发送过期通知
    5. 如果是 jiahe 版，通知家庭主账号
    6. 记录审计日志
    """
    expired_list = check_expired_subscriptions()

    for item in expired_list:
        user_id = item["user_id"]
        expire_subscription(user_id)

    return {
        "success": True,
        "data": {
            "expired_count": len(expired_list),
            "expired_users": expired_list,
        }
    }


# ---- 家庭席位 API ----

@router.get("/family-seats", response_model=dict)
async def get_family_seats_endpoint(user_id: str = Depends(_payment_user), session: Session = Depends(get_session)):
    from app.services.family_seats import seats_info
    return {"success": True, "data": seats_info(session, user_id)}


@router.post("/family-seats/bind", response_model=dict)
async def bind_family_member_endpoint(
    member_name: str = Query(..., min_length=1, max_length=64, pattern=r".*\S.*"),
    member_user_id: Optional[str] = Query(None, min_length=1, max_length=64),
    user_id: str = Depends(_payment_user),
    session: Session = Depends(get_session),
):
    from app.services.family_seats import bind_seat
    return {"success": True, "data": bind_seat(session, user_id, member_name, member_user_id)}


@router.post("/family-seats/unbind", response_model=dict)
async def unbind_family_member_endpoint(
    member_user_id: Optional[str] = Query(None, min_length=1, max_length=64),
    member_index: Optional[int] = Query(None, ge=0),
    seat_id: Optional[str] = Query(None, min_length=1, max_length=64),
    user_id: str = Depends(_payment_user),
    session: Session = Depends(get_session),
):
    from app.services.family_seats import unbind_seat
    return {"success": True, "data": unbind_seat(session, user_id, member_user_id, member_index, seat_id)}


# ============================================================
#              向后兼容 API（保留原有签名）
# ============================================================

@router.get("", response_model=dict)
async def get_subscription(user_id: str = Query(..., description="用户ID；不传由服务端按令牌补上本人"), session: Session = Depends(get_session)):
    from app.services.store_restore import hydrate_restore
    hydrate_restore(session, user_id)
    """获取订阅状态"""
    sub = get_user_subscription(user_id)

    return {
        "success": True,
        "data": {
            "plan": sub.plan,
            "status": sub.status,
            "expires_at": sub.expires_at,
            "features": sub.features,
            "auto_renew": sub.auto_renew
        }
    }


def _request_locale_dep(
    accept_language: Optional[str] = Header(None, alias="Accept-Language"),
    app_market: Optional[str] = Header(None, alias="X-App-Market"),
    region: Optional[str] = Header(None, alias="X-Region"),
):
    from app.locale_context import resolve_locale
    return resolve_locale(accept_language, app_market, region)


def _global_plans(current_plan: str) -> list:
    """国际版档位：数据只从 app/seasons_plans.py 读（唯一定义），格式与国内 /plans 保持一致，字段多一个 currency。"""
    from app.seasons_plans import PLANS, canonical_plan_id
    current = canonical_plan_id(current_plan) or "free"
    flags = {
        "free": dict(basic_chat=True, solar_terms=True, unlimited_chat=False, today_plan=False, deep_suggestions=False, weekly_summary=False, family=False),
        "premium": dict(basic_chat=True, solar_terms=True, unlimited_chat=True, today_plan=True, deep_suggestions=False, weekly_summary=True, family=False),
        "family": dict(basic_chat=True, solar_terms=True, unlimited_chat=True, today_plan=True, deep_suggestions=False, weekly_summary=True, family=True),
    }
    out = []
    for pid, plan in PLANS.items():
        yearly = plan.get("yearly_price") or None
        out.append({
            "id": pid,
            "name": plan["name"],
            "price": None if yearly else 0,
            "price_yearly": yearly,
            "price_cents": None if yearly else 0,
            "price_yearly_cents": int(round(yearly * 100)) if yearly else None,
            "currency": plan.get("currency", "usd"),
            "period": plan.get("period"),
            "period_name": "year" if plan.get("period") else None,
            "features": flags.get(pid, {}),
            "feature_list": plan.get("features", []),
            "is_current": pid == current,
            "description": plan.get("description", ""),
            "trial_days": plan.get("trial_days", 0),
            "family_seats": max(0, int(plan.get("family_members", 0)) - 1) if pid == "family" else 0,
            "on_sale": True,
        })
    return out


@router.get("/plans", response_model=dict)
async def get_plans(
    user_id: Optional[str] = Query(None, description="可选；套餐列表是公开信息，不需要登录"),
    loc=Depends(_request_locale_dep),
):
    """获取订阅计划列表（4级）。不带身份时只给套餐，当前订阅按免费版。

    国际版（SEASONS）返回英文档位 Free / Premium / Family（美元、只卖年付，见 app/seasons_plans.py），
    不再把国内的「免费版 / 内容订阅 / 会员 / 家和版」中文套餐和人民币价格漏给国际用户（I-07）。
    """
    current_sub = get_user_subscription(user_id or "")
    if loc.is_global:
        return {"success": True, "data": _global_plans(getattr(current_sub, "plan", "free"))}

    plans = []
    for key, plan in SUBSCRIPTION_PLANS.items():
        plans.append({
            "id": plan["id"],
            "name": plan["name"],
            "price": plan.get("price"),
            "price_yearly": plan.get("price_yearly"),
            "price_cents": plan.get("price_cents"),
            "price_yearly_cents": plan.get("price_yearly_cents"),
            "period": plan.get("period"),
            "period_name": plan.get("period_name"),
            "features": plan["features"],
            "is_current": plan["id"] == current_sub.plan,
            "description": _get_plan_description(plan["id"]),
            "family_seats": plan.get("family_seats", 0),
            **_plan_sale_fields(plan["id"]),
        })

    return {"success": True, "data": plans}


def _get_plan_description(plan_id: str) -> str:
    def chats(pid: str) -> str:
        limit = daily_chat_limit_for_plan(pid)
        return "不限次数对话" if limit == -1 else f"每天 {limit} 次对话"

    descriptions = {
        "free": f"基础功能，{chats('free')}，满足日常养生需求",
        "yangxin": f"{chats('yangxin')}+今日计划，适合养生爱好者",
        "yiyang": f"{chats('yiyang')}+今日计划，对话次数是养心版的两倍",
        "jiahe": f"家庭共享（{SUBSCRIPTION_PLANS['jiahe']['family_seats']} 个家人席位），适合全家使用",
    }
    return descriptions.get(plan_id, "")


@router.post("/subscribe", response_model=dict)
async def subscribe(
    request: SubscribeRequest,
    user_id: str = Depends(_payment_user),
):
    """旧入口仅允许选择免费版；付费会员必须走服务端验签支付流程。"""
    plan_id = request.plan

    if plan_id not in SUBSCRIPTION_PLANS:
        raise HTTPException(status_code=400, detail="订阅计划不存在")

    plan = SUBSCRIPTION_PLANS[plan_id]
    if plan["price"] != 0:
        return {
            "success": False,
            "code": "payment_required",
            "message": "付费会员请通过创建订单接口完成支付",
        }

    subscriptions[user_id] = {
        "plan": plan_id,
        "status": "active",
        "expires_at": None,
        "auto_renew": False,
        "platform": request.platform,
        "subscribed_at": datetime.now(timezone.utc).isoformat()
    }

    if user_id not in purchase_history:
        purchase_history[user_id] = []

    purchase_history[user_id].append({
        "plan": plan_id,
        "price": plan.get("price", 0),
        "platform": request.platform,
        "subscribed_at": datetime.now(timezone.utc).isoformat()
    })

    return {
        "success": True,
        "data": {
            "plan": plan_id,
            "status": "active",
            "expires_at": None,
            "features": plan["features"]
        }
    }


@router.post("/cancel", response_model=dict)
async def cancel_subscription(user_id: str = Depends(_payment_user)):
    """取消订阅"""
    if user_id in subscriptions:
        sub = subscriptions[user_id]
        if not transition_status(sub.get("status", "active"), "cancelled"):
            raise HTTPException(status_code=400, detail=f"无法从 {sub.get('status')} 状态取消订阅")
        sub["auto_renew"] = False
        sub["status"] = "cancelled"

    return {
        "success": True,
        "message": "订阅已取消，到期后将降级为免费版"
    }


@router.post("/restore-purchase", response_model=dict)
async def restore_purchase_v2(
    request: RestorePurchaseRequest,
    user_id: str = Depends(_payment_user),
    session: Session = Depends(get_session),
):
    """旧路径复用正式平台验证，不允许仅凭本地历史延长权益。"""
    return await restore_purchase(request, user_id=user_id, session=session)


@router.get("/history", response_model=dict)
async def get_purchase_history(user_id: str = Depends(_payment_user), session: Session = Depends(get_session)):
    """获取购买历史"""
    from sqlalchemy import select
    from app.simple_models import StorePurchase
    history = [item for item in purchase_history.get(user_id, []) if item.get("platform") not in {"iap_ios", "iap_android"}]
    history += [{"plan": row.plan, "platform": f"iap_{row.store}",
                 "transaction_id": row.transaction_key, "source": "restore",
                 "expires_at": datetime.fromtimestamp(row.expires_at, timezone.utc).isoformat(),
                 "receipt_hash": row.receipt_hash}
                for row in session.scalars(select(StorePurchase).where(StorePurchase.user_id == user_id).order_by(StorePurchase.verified_at))]

    return {
        "success": True,
        "data": history
    }


@router.post("/verify-receipt", response_model=dict)
async def verify_receipt(
    receipt: str = Query(...),
    platform: str = Query("ios"),
    user_id: str = Depends(_payment_user),
):
    """查询参数会泄露收据且旧实现未验签，因此永久停用。"""
    del receipt, platform, user_id
    raise HTTPException(status_code=410, detail="请使用 POST /verify-receipt-v2")


@router.post("/verify-receipt-v2", response_model=dict)
async def verify_receipt_v2(
    request: ReceiptVerifyBody,
    user_id: str = Depends(_payment_user),
    session: Session = Depends(get_session),
):
    """验证应用内购收据；权益只取平台验证结果，不信任客户端计划或用户。"""
    if not request.receipt_data:
        raise HTTPException(status_code=400, detail="收据数据不能为空")
    if request.platform not in {"ios", "android"}:
        raise HTTPException(status_code=400, detail="不支持的内购平台")
    restore_request = RestorePurchaseRequest(
        platform=request.platform,
        receipt=request.receipt_data if request.platform == "ios" else None,
        purchase_token=request.receipt_data if request.platform == "android" else None,
        product_id=request.product_id,
        transaction_id=request.transaction_id,
        user_id=user_id,
    )
    return await restore_purchase(restore_request, user_id=user_id, session=session)


# ---- 旧版发起支付（兼容） ----

@router.post("/purchase", response_model=dict)
async def create_purchase(
    request: PurchaseRequest,
    user_id: str = Depends(_payment_user),
):
    """旧路径复用正式创建订单逻辑，不维护第二套支付实现。"""
    return await create_order(
        CreateOrderRequest(product_id=request.product_id, platform=request.platform), user_id
    )


# ---- 旧版验签（兼容） ----

@router.post("/verify", response_model=dict)
async def verify_purchase(request: PurchaseVerifyRequest):
    """支付回调验签（向后兼容）"""
    del request
    raise HTTPException(status_code=410, detail="客户端验签入口已停用，请使用支付平台异步通知")


# ============ 支付宝兼容接口 ============

@router.post("/alipay/create-order", response_model=dict)
async def alipay_create_order(
    request: AlipayOrderRequest,
    user_id: str = Depends(_payment_user),
):
    """创建支付宝订单（向后兼容）"""
    if request.plan not in SUBSCRIPTION_PLANS:
        raise HTTPException(status_code=400, detail="订阅计划不存在")

    if request.plan == "free":
        raise HTTPException(status_code=400, detail="免费方案无需创建支付订单")
    return await create_order(
        CreateOrderRequest(
            product_id={"yangxin": "content_yearly", "yiyang": "member_yearly"}.get(request.plan, f"{request.plan}_yearly"),
            platform="alipay",
        ),
        user_id,
    )


@router.post("/alipay/verify", response_model=dict)
async def alipay_verify(request: PaymentVerifyRequest):
    """客户端不得自报支付成功；支付宝只通过正式异步通知验签入账。"""
    raise HTTPException(
        status_code=410,
        detail="该接口已停用，请使用 /api/v1/payments/alipay/notify",
    )


@router.get("/orders/{order_id}", response_model=dict)
async def query_order(
    order_id: str,
    user_id: str = Depends(_payment_user),
):
    """查询订单状态（通用）"""
    order = _get_payment_order(order_id)
    if not order:
        raise HTTPException(status_code=404, detail="订单不存在")
    if os.getenv("APP_ENV") != "testing" and order.get("user_id") != user_id:
        raise HTTPException(status_code=404, detail="订单不存在")

    return {
        "success": True,
        "data": {
            "id": order["id"],
            "order_no": order.get("order_no", order["id"]),
            "user_id": order.get("user_id"),
            "product_id": order.get("product_id"),
            "tier": order.get("tier", order.get("plan", "")),
            "amount_cents": order.get("amount_cents", 0),
            "amount_display": f"¥{order.get('amount_cents', 0) / 100:.2f}",
            "currency": order.get("currency", "CNY"),
            "status": order["status"],
            "platform": order.get("platform", ""),
            "created_at": order.get("created_at"),
            "expires_at": order.get("expires_at"),
            "paid_at": order.get("paid_at"),
            "transaction_id": order.get("transaction_id"),
        }
    }


@router.get("/alipay/order/{order_id}", response_model=dict)
async def alipay_query_order(
    order_id: str,
    user_id: str = Depends(_payment_user),
):
    """查询支付宝订单状态（向后兼容）"""
    order = _get_payment_order(order_id)
    if not order:
        raise HTTPException(status_code=404, detail="订单不存在")
    if os.getenv("APP_ENV") != "testing" and order.get("user_id") != user_id:
        raise HTTPException(status_code=404, detail="订单不存在")

    return {
        "success": True,
        "data": {
            "order_id": order["id"],
            "order_no": order.get("order_no", order["id"]),
            "plan": order.get("plan", order.get("tier", "")),
            "amount_cents": order.get("amount_cents", 0),
            "amount_display": f"¥{order.get('amount_cents', 0) / 100:.2f}",
            "status": order["status"],
            "created_at": order["created_at"],
            "paid_at": order.get("paid_at"),
        }
    }


# ============ Stripe 旧接口（国内版永久停用） ============

@router.post("/stripe/create-checkout", response_model=dict)
async def stripe_create_checkout(request: StripeCheckoutRequest):
    """国内版不创建 Stripe 测试会话。"""
    del request
    raise HTTPException(status_code=410, detail="国内版不支持 Stripe，请使用支付宝或微信支付")


@router.post("/stripe/webhook", response_model=dict)
async def stripe_webhook(request: StripeWebhookRequest):
    """国内版不接收 Stripe 事件，避免未验签事件开通权益。"""
    del request
    raise HTTPException(status_code=410, detail="国内版 Stripe 回调已停用")


# ============ 过期检查（向后兼容） ============

@router.get("/check-expiry", response_model=dict)
async def check_expiry():
    """检查所有已过期订阅（向后兼容）"""
    expired = check_expired_subscriptions()

    for item in expired:
        expire_subscription(item["user_id"])

    return {
        "success": True,
        "data": {
            "expired_count": len(expired),
            "expired_users": expired,
        }
    }


# ============ 使用量统计 ============

@router.get("/usage", response_model=dict)
async def get_usage_stats(user_id: str = Depends(_payment_user)):
    """获取用户使用量统计"""
    stats = usage_stats.get(user_id, {
        "chat_count": 0,
        "api_calls": 0,
        "feature_uses": {},
        "period_start": datetime.now(timezone.utc).isoformat(),
    })

    sub = get_user_subscription(user_id)

    # 对话额度取权益注册表（以前免费写 10、付费写「无限」，与实际执行的 20 / 200 不符）
    api_limits = {"free": 50, "yangxin": -1, "yiyang": -1, "jiahe": -1}
    plan_id = sub.plan if sub.plan in SUBSCRIPTION_PLANS else "free"
    limit = {"daily_chat": daily_chat_limit_for_plan(plan_id), "daily_api": api_limits.get(plan_id, 50)}

    return {
        "success": True,
        "data": {
            "plan": sub.plan,
            "usage": stats,
            "limits": {
                "daily_chat": "unlimited" if limit["daily_chat"] == -1 else limit["daily_chat"],
                "daily_api": "unlimited" if limit["daily_api"] == -1 else limit["daily_api"],
            },
            "usage_percentage": {
                "chat": 0 if limit["daily_chat"] == -1 else (stats["chat_count"] / limit["daily_chat"] * 100),
                "api": 0 if limit["daily_api"] == -1 else (stats["api_calls"] / limit["daily_api"] * 100),
            }
        }
    }


@router.post("/usage/record", response_model=dict)
async def record_usage_endpoint(
    user_id: str = Depends(_payment_user),
    type: str = Query(...),
    amount: int = Query(1),
):
    """手动记录使用量"""
    record_usage(user_id, type, amount)
    return {"success": True, "message": "使用量已记录"}
