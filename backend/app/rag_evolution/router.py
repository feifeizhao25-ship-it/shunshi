"""管理端：触发自进化、查看待审队列、发布与回滚。"""
from __future__ import annotations

import os
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from app.router.admin_auth import get_current_admin

from .pipeline import EvolutionStore, approve, online_entries, rollback, run_cycle

router = APIRouter(prefix="/api/v1/admin/rag-evolution", tags=["rag-evolution"])


def get_store() -> EvolutionStore:
    root = os.environ.get("RAG_EVOLUTION_DIR") or str(Path(__file__).resolve().parent / "state")
    return EvolutionStore(Path(root))


class ApproveBody(BaseModel):
    entry_id: str = Field(min_length=1, max_length=80)


@router.post("/run")
def trigger_run(admin: str = Depends(get_current_admin), store: EvolutionStore = Depends(get_store)):
    result = run_cycle(store)
    result["triggered_by"] = admin
    return result


@router.get("/pending")
def pending(admin: str = Depends(get_current_admin), store: EvolutionStore = Depends(get_store)):
    return {"status": "pending_review", "entries": store.queue(), "reviewer": admin}


@router.get("/live")
def live(admin: str = Depends(get_current_admin), store: EvolutionStore = Depends(get_store)):
    return {"version": store.live().get("version"), "entries": online_entries(store)}


@router.post("/approve")
def publish(body: ApproveBody, admin: str = Depends(get_current_admin), store: EvolutionStore = Depends(get_store)):
    try:
        published = approve(store, body.entry_id, admin)
    except KeyError:
        raise HTTPException(status_code=404, detail="待审核条目不存在")
    except ValueError as exc:
        raise HTTPException(status_code=409, detail=str(exc))
    return published


@router.post("/rollback")
def undo(admin: str = Depends(get_current_admin), store: EvolutionStore = Depends(get_store)):
    try:
        restored = rollback(store)
    except ValueError:
        raise HTTPException(status_code=409, detail="没有可回滚的版本")
    return {"rolled_back_by": admin, "live": restored}
