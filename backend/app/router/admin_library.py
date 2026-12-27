"""管理端资料库审核：列出待审核条目、预览开关、人工放行。审核人姓名必须由操作者填写，系统不代签。"""
from __future__ import annotations

import json
from datetime import date

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

from app.library import releases, store
from app.library_live import review

router = APIRouter(prefix="/api/v1/admin/library", tags=["资料库审核"])


class ApproveBody(BaseModel):
    reviewer: str = Field(..., min_length=1, max_length=40)
    note: str = Field(default="", max_length=200)


class PreviewBody(BaseModel):
    enabled: bool


def _write_doc(doc: dict) -> None:
    d = store.data_dir()
    d.mkdir(parents=True, exist_ok=True)
    (d / "reference_entries.json").write_text(json.dumps(doc, ensure_ascii=False, indent=2), "utf-8")


def _write_state(state: dict) -> None:
    d = store.data_dir()
    d.mkdir(parents=True, exist_ok=True)
    (d / "library_state.json").write_text(json.dumps(state, ensure_ascii=False, indent=1, sort_keys=True), "utf-8")


@router.get("/entries")
def list_entries():
    today = date.today()
    items = store.annotated(today, "zh", preview=True, include_hidden=True)
    pending = [e for e in items if e.get("review_status") == "待审核"]
    approved = [e for e in items if e.get("review_status") == "已审核"]
    return {
        "success": True,
        "preview_pending": store.show_pending(),
        "pending_count": len(pending),
        "approved_count": len(approved),
        "entries": items,
    }


@router.post("/preview")
def set_preview(body: PreviewBody):
    state = store.load_state()
    state["preview_pending"] = bool(body.enabled)
    _write_state(state)
    return {"success": True, "preview_pending": store.show_pending()}


@router.post("/approve/{entry_id}")
def approve_entry(entry_id: str, body: ApproveBody):
    reviewer = (body.reviewer or "").strip()
    if not reviewer:
        raise HTTPException(status_code=422, detail="请填写审核人姓名")
    d = store.data_dir()
    d.mkdir(parents=True, exist_ok=True)
    doc = store.load_document()
    state = store.load_state()
    try:
        if not releases.list_releases(d):
            releases.record(d, doc, action="baseline", entry_id="-", reviewer=reviewer, note="管理端第一次审核前的工作文档")
        review.approve(doc, state, entry_id, reviewer, date.today(), snapshots_dir=d / "snapshots", log_path=d / "library_review_log.jsonl")
    except review.ReviewError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from None
    _write_doc(doc)
    _write_state(state)
    releases.record(d, doc, action="approve", entry_id=entry_id, reviewer=reviewer, note=body.note)
    return {"success": True, "id": entry_id, "review_status": "已审核"}
