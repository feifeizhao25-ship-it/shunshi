"""暖时禾后端骨架入口：单 FastAPI 应用，按模块分 router。"""

from contextlib import asynccontextmanager
import asyncio
import importlib
import pkgutil

from fastapi import APIRouter, Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import Settings
from .db import init_db, make_engine, make_session_factory
from .db.database import engine as product_engine, init_db as init_product_db
from .database.db import close_all_test_connections, init_db as init_record_store
from .models.base import Base as product_model_base
from .routers import chat, content, feedback, health, library, memory, reflections, seasons, settings as settings_router, subscription, user


# 国际版 SEASONS 专用的模块，国内版不挂载：
# - stripe / seasons_subscription：境外支付与美元定价；
# - audio_v2 / first_insight / localization / western_bridge / cultural_stories：国际版的英文内容。
#   audio_v2 复用 seasons_audio 的英文音频库（标题英文、链接指向 audio.seasons.app）；first_insight 的
#   "Welcome to SEASONS"；后三个自己的说明就写着「暖时禾国际版」，面向西方用户。
# - seasons_chat：``POST /ai/chat`` 英文人设、不登录可用、user_id 由客户端自报（额度形同虚设）；
# - seasons_api / seasons_home / seasons_family / seasons_audio：国际版的用户、家庭与内容接口，
#   其中 ``/api/v1/seasons/user/{user_id}`` 的删除与导出不校验身份。
# 国内客户端的对话页仍调 ``/ai/chat``，由 routers/chat.py 的 legacy_router 接到国内对话链路。
INTERNATIONAL_ONLY_MODULES = frozenset(
    {
        "stripe",
        "seasons_api",
        "seasons_audio",
        "seasons_chat",
        "seasons_family",
        "seasons_home",
        "seasons_subscription",
        "audio_v2",
        "first_insight",
        "localization",
        "western_bridge",
        "cultural_stories",
    }
)


# 暂不上线的模块：内容没有经过有资质的人审核，先不挂载，审核通过再从这里移出。
# - tcm_medication：15 种中成药的「每次 6-9g、一日 2-3 次」「饭前/饭后」「配伍禁忌」是同一套
#   模板文字，没有来源；给出剂量、服法与配伍结论属于用药指导，需要执业药师/中医师审核。
#   应用自己的安全规则（app/safety/config.py）本来就不允许 AI 说出这类话，数据接口更不该有。
PENDING_REVIEW_MODULES = {
    "tcm_medication": "剂量、服法、配伍禁忌无来源，需执业药师/中医师审核后再上线",
}


def _include_product_routers(app: FastAPI) -> None:
    """Mount every production router under ``app.router``.

    Keeping this discovery fail-closed ensures a missing runtime dependency or
    broken router prevents release instead of silently shipping a partial API.
    """
    from fastapi import Depends

    from . import router as product_router_package
    from .product_access import product_access_guard

    mounted = {id(route) for route in app.router.routes}
    # 已由核心路由提供的 (方法, 路径) 不再重复挂载：Starlette 按注册顺序只会命中第一个，
    # 后挂的同名接口永远不可达，还会产生 Duplicate Operation ID（例如 /api/v1/auth/guest-login）。
    taken = {(m, getattr(r, "path", None)) for r in app.router.routes for m in (getattr(r, "methods", None) or ())}
    for module_info in pkgutil.iter_modules(product_router_package.__path__):
        if module_info.name.startswith("_"):
            continue
        if module_info.name in INTERNATIONAL_ONLY_MODULES or module_info.name in PENDING_REVIEW_MODULES:
            continue
        module = importlib.import_module(f"{product_router_package.__name__}.{module_info.name}")
        candidate = getattr(module, "router", None)
        if candidate is not None and id(candidate) not in mounted:
            needs_prefix = not candidate.prefix and any(
                getattr(route, "path", None) == "" for route in candidate.routes
            )
            prefix = f"/api/v1/{module_info.name.replace('_', '-')}" if needs_prefix else ""
            fresh = APIRouter()
            for route in candidate.routes:
                full = prefix + getattr(route, "path", "")
                methods = getattr(route, "methods", None) or ()
                if methods and all((m, full) in taken for m in methods):
                    continue
                fresh.routes.append(route)
            candidate_routes = fresh
            # 默认关着：见 app/product_access.py。
            app.include_router(
                candidate_routes, prefix=prefix, dependencies=[Depends(product_access_guard)]
            )
            mounted.add(id(candidate))


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or Settings()

    if settings.env == "production" and (
        len(settings.jwt_secret) < 32 or not settings.cors_origin_list()
    ):
        raise RuntimeError("生产环境必须配置至少 32 位 SHUNSHI_JWT_SECRET 和明确的 SHUNSHI_CORS_ORIGINS")

    # 生产环境不允许回落到 SQLite 缺省值。
    #
    # `Settings` 的 env_prefix 是 "SHUNSHI_"，而 docker-compose.yml 里写的是
    # 不带前缀的 DATABASE_URL —— pydantic-settings 根本不读它。于是
    # database_url 悄悄用了缺省值 sqlite:///./shunshi_dev.db，落在容器的
    # WORKDIR /app 下，而 compose 只把 /app/data 和 /app/logs 做成了 volume。
    #
    # 结果：postgres 容器健康地跑着、一个字节都没写进去；用户数据全在
    # 容器可写层里，**下一次 docker compose up --build 就清零**。
    #
    # JWT 与 CORS 都是 fail-closed 的，唯独"数据存在哪"不是——偏偏它是
    # 唯一一个错了不会报错、只会在重新部署那天才暴露的配置。补上。
    if settings.env == "production" and settings.database_url.startswith("sqlite"):
        raise RuntimeError(
            "生产环境必须显式配置 SHUNSHI_DATABASE_URL（PostgreSQL DSN）。"
            "当前回落到了 SQLite 缺省值，数据不会持久化。"
            "注意变量名要带 SHUNSHI_ 前缀，不带前缀的 DATABASE_URL 不会被读取。"
        )

    import os

    legacy_secret = os.environ.get("JWT_SECRET", "")
    if legacy_secret and settings.jwt_secret and legacy_secret != settings.jwt_secret:
        # 登录接口与核心接口必须用同一把密钥，否则登录成功后处处 401（见 core/settings.py）。
        raise RuntimeError("JWT_SECRET 与 SHUNSHI_JWT_SECRET 同时配置且不一致；只保留 SHUNSHI_JWT_SECRET")

    engine = make_engine(settings.database_url)

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        init_db(engine)  # 启动建表，对齐见己 init_db 惯例
        init_product_db()
        product_model_base.metadata.create_all(product_engine)
        init_record_store()
        from .feature_flags.store import flag_store
        flag_store.ensure_tables()
        from .rag.knowledge_base import load_knowledge_bases

        load_knowledge_bases()
        recovery_stop = asyncio.Event()
        recovery_task = None
        erasure_task = None
        if settings.env == "production":
            from .services.payment_recovery import payment_recovery_loop
            recovery_task = asyncio.create_task(payment_recovery_loop(app, recovery_stop))
            from .services.erasure_recovery import erasure_recovery_loop
            erasure_task = asyncio.create_task(erasure_recovery_loop(app, recovery_stop))
        from .self_evolution.scheduler import get_evolution_scheduler
        evolution_scheduler = get_evolution_scheduler()
        await evolution_scheduler.start()
        try:
            yield
        finally:
            await evolution_scheduler.stop()
            recovery_stop.set()
            if recovery_task is not None:
                await recovery_task
            if erasure_task is not None:
                await erasure_task
            close_all_test_connections()
            engine.dispose()

    app = FastAPI(
        title="暖时禾 API",
        version="0.1.0",
        docs_url=None if settings.env == "production" else "/docs",
        lifespan=lifespan,
    )
    from .errors import install_chinese_error_handlers

    install_chinese_error_handlers(app)
    app.state.settings = settings
    app.state.engine = engine
    app.state.session_factory = make_session_factory(engine)
    from .services.membership_status import bind_session_factory
    bind_session_factory(app.state.session_factory)

    from .middleware.user_concurrency import UserConcurrencyMiddleware
    from .services.language_guard import LanguageGuardMiddleware

    app.add_middleware(LanguageGuardMiddleware)
    app.add_middleware(UserConcurrencyMiddleware)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list() or ["http://localhost:3000"],
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
        # 客户端会带 ngrok 标记、幂等键和请求号。只放行三个头时，浏览器预检直接 400，登录和对话都发不出去。
        allow_headers=["*"],
    )

    app.include_router(health.router)
    # The production auth contract accepts the email/password payload used by
    # the shipped clients. Mount only those overlapping account primitives
    # before the legacy skeleton user router. Other legacy account endpoints
    # (data export/deletion and guest auth) remain authoritative; mounting the
    # whole production router here would silently replace their response
    # contracts because Starlette resolves duplicate paths by registration
    # order.
    from .router import auth as product_auth_router
    auth_compat = APIRouter()
    preferred_auth_paths = {
        "/api/v1/auth/register",
        "/api/v1/auth/login",
        "/api/v1/auth/refresh",
        "/api/v1/auth/me",
    }
    auth_compat.routes.extend(
        route
        for route in product_auth_router.router.routes
        if getattr(route, "path", None) in preferred_auth_paths
    )
    app.include_router(auth_compat)
    # These authenticated core routes remain authoritative. The legacy content
    # proxy is intentionally excluded because the production content router
    # below owns the public catalogue and search contract.
    app.include_router(user.router)
    app.include_router(user.profile_router)
    from .alerts.router import router as alerts_router
    from .growth.router import admin_router as growth_admin_router
    from .growth.router import events_router as growth_events_router
    from .product_access import product_access_guard

    app.include_router(alerts_router, dependencies=[Depends(product_access_guard)])
    app.include_router(growth_events_router, dependencies=[Depends(product_access_guard)])
    app.include_router(growth_admin_router, dependencies=[Depends(product_access_guard)])
    app.include_router(memory.router)
    app.include_router(chat.router)
    app.include_router(chat.legacy_router)
    app.include_router(subscription.router)
    app.include_router(reflections.router)
    app.include_router(feedback.router)
    app.include_router(settings_router.router)
    app.include_router(seasons.router)
    app.include_router(library.router)
    from .rag_evolution.router import router as rag_evolution_router

    app.include_router(rag_evolution_router)
    from .self_evolution.router import router as self_evolution_router
    from .routers.vip_memory import router as vip_memory_router
    app.include_router(self_evolution_router)
    app.include_router(vip_memory_router)
    # Only mount the authenticated proxy endpoints from the skeleton content
    # module. Its /contents routes are placeholders and must not shadow the
    # seeded, production catalogue discovered below.
    content_proxy = APIRouter()
    content_proxy_paths = {
        "/api/v1/cms/content/{content_id}",
        "/api/v1/seasons/audio/{audio_id}",
    }
    content_proxy.routes.extend(
        route
        for route in content.router.routes
        if getattr(route, "path", None) in content_proxy_paths
    )
    app.include_router(content_proxy)
    _include_product_routers(app)
    # 隐私政策、医疗免责声明：客户端「隐私政策」入口、应用商店审核与 nginx 的 /privacy 都指向这里。
    # 原来 app/static 在镜像里，却没有任何路由挂出来——/static/privacy-policy.html 一直是 404。
    from pathlib import Path

    from fastapi.staticfiles import StaticFiles

    app.mount("/static", StaticFiles(directory=Path(__file__).resolve().parent / "static"), name="static")
    return app


app = create_app()
