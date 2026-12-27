"""手表、音箱、车机这一轮不挂路由。WEARABLE_ROUTES 留空就是关闭。"""
from __future__ import annotations

import os


def wearable_routes_open() -> bool:
    return os.environ.get("WEARABLE_ROUTES", "").strip().lower() in {"1", "true", "yes"}
