"""暖时禾 VIP 私域长期记忆路由（严格校验 VIP 权限）。"""
from __future__ import annotations

from fastapi import APIRouter, Header, HTTPException
from pydantic import BaseModel, Field

from ..services.vip_memory import VipPermissionError, get_vip_memory_service

router = APIRouter(prefix="/api/v1/vip/memory", tags=["vip-memory"])


class VipMemoryCreateRequest(BaseModel):
    user_id: str = Field(..., min_length=1)
    category: str = Field(default="constitution")
    content: str = Field(..., min_length=1, max_length=500)
    tags: list[str] = Field(default_factory=list)


@router.post("")
def add_vip_memory(
    body: VipMemoryCreateRequest,
    x_user_tier: str = Header(default="free", alias="X-User-Tier"),
) -> dict:
    try:
        return get_vip_memory_service().add_memory(
            user_id=body.user_id,
            tier=x_user_tier,
            category=body.category,
            content=body.content,
            tags=body.tags,
        )
    except VipPermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.get("")
def list_vip_memories(
    user_id: str,
    q: str = "",
    category: str | None = None,
    x_user_tier: str = Header(default="free", alias="X-User-Tier"),
) -> dict:
    try:
        items = get_vip_memory_service().search_memories(
            user_id=user_id,
            tier=x_user_tier,
            query=q,
            category=category,
        )
        return {"items": items, "count": len(items)}
    except VipPermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc


@router.get("/export")
def export_vip_memories(
    user_id: str,
    x_user_tier: str = Header(default="free", alias="X-User-Tier"),
) -> dict:
    try:
        return get_vip_memory_service().export_memories(user_id=user_id, tier=x_user_tier)
    except VipPermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc


@router.delete("")
def forget_vip_memories(
    user_id: str,
    x_user_tier: str = Header(default="free", alias="X-User-Tier"),
) -> dict:
    try:
        removed = get_vip_memory_service().forget_all(user_id=user_id, tier=x_user_tier)
        return {"deleted": removed}
    except VipPermissionError as exc:
        raise HTTPException(status_code=403, detail=str(exc)) from exc
