"""暖时禾自进化只读运维状态路由（绝不暴露任何密钥或内部凭证）。"""
from __future__ import annotations

from fastapi import APIRouter

from .scheduler import get_evolution_scheduler

router = APIRouter(prefix="/api/v1/evolution", tags=["self-evolution"])


@router.get("/status")
def read_evolution_status() -> dict:
    return get_evolution_scheduler().status()
