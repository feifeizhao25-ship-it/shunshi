"""配置管理：全部走环境变量，未配置的关键项 fail-closed（见各 router）。"""

import os

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="SHUNSHI_", env_file=".env", extra="ignore")

    env: str = "development"  # development / test / production
    # 数据库：缺省用本地 SQLite 便于开发；生产必须显式给 PostgreSQL DSN
    database_url: str = "sqlite:///./shunshi_dev.db"
    redis_url: str = ""  # 未配置 → /api/health 中 redis 项 down；对话额度也会 503
    jwt_secret: str = ""  # 未配置 → 签发/校验 JWT 一律 503（fail-closed）
    jwt_ttl_seconds: int = 604800  # 7 天
    model_router_url: str = ""  # 可选外部网关；空则进程内直连境内模型
    sms_provider_url: str = ""
    sms_provider_token: str = ""
    payment_callback_secret: str = ""  # 未配置 → 购买回调 503 configured:false
    content_source_url: str = ""  # 内容源（CMS/音频）基址，未配置 → /api/v1/contents* 等 503
    cors_origins: str = ""  # 逗号分隔
    # 增长系统。外部嵌入、重排和发布默认关闭，不读取真实密钥。
    growth_arpu_yuan: float = 600
    growth_embedding_provider: str = "local"  # local | bge-m3
    growth_reranker: str = "local"  # local | bge-reranker-v2-m3
    growth_embedding_url: str = ""
    growth_reranker_url: str = ""
    growth_allow_publish: bool = False
    growth_allow_paid_ads: bool = False
    growth_allow_in_app_cards: bool = False
    growth_allow_app_push: bool = False
    # 注册来源题「从哪知道我们」。环境变量 SHUNSHI_GROWTH_SIGNUP_SOURCE_ENABLED，默认关闭。
    growth_signup_source_enabled: bool = False
    # 打开后增长发布全部停住。默认关着，表示没有急停。
    kill_switch: bool = False
    # 自有网站发布接收口 POST /api/v1/growth/publish/website（环境变量 SHUNSHI_GROWTH_PUBLISH_RECEIVER_ENABLED）。
    # 默认关闭；令牌另读 OPENCLAW_SHUNSHI_PUBLISH_TOKEN。见 docs/GROWTH_PUBLISH_WEBSITE_RECEIVER_2026-11-19.md
    growth_publish_receiver_enabled: bool = False

    def cors_origin_list(self) -> list[str]:
        return [item.strip() for item in self.cors_origins.split(",") if item.strip()]

    @model_validator(mode="after")
    def _compat_unprefixed_runtime_urls(self):
        """部分环境只配了不带前缀的 REDIS_URL。对话额度读 settings.redis_url，读不到就 503。

        数据库仍只认 SHUNSHI_DATABASE_URL，避免悄悄落到错误的库。
        """
        if (self.redis_url or "").strip():
            return self
        # 调用方显式传入空字符串时保持 fail-closed，避免测试夹具被环境里的 REDIS_URL 污染。
        if "redis_url" in self.model_fields_set:
            return self
        fallback = (os.environ.get("REDIS_URL") or "").strip()
        if fallback:
            self.redis_url = fallback
        return self
