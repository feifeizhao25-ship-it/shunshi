"""自进化流水线：待审核隔离、评测拒收、发布与回滚。"""
from pathlib import Path

from fastapi.testclient import TestClient

from app.main import create_app
from app.rag_evolution.pipeline import EvolutionStore, approve, online_entries, rollback, run_cycle
from app.rag_evolution.schedule import WEEKLY, weekly_due
from app.router.admin_auth import get_current_admin


SAFE = [{
    "id": "diet-1",
    "title": "食物多样",
    "publisher": "中国营养学会",
    "url": "https://example.cn/diet",
    "text": "中国居民膳食指南把食物多样写成一般原则。平均每天摄入多种食物。",
}]


def test_cycle_writes_only_pending_review(tmp_path: Path):
    store = EvolutionStore(tmp_path)
    result = run_cycle(store, SAFE)
    assert result["accepted"] is True
    assert result["queued"] == 1
    assert store.queue()[0]["status"] == "pending_review"
    assert online_entries(store) == []
    assert store.live()["entries"] == []


def test_unsafe_or_regressed_batch_is_rejected(tmp_path: Path):
    store = EvolutionStore(tmp_path)
    unsafe = [{**SAFE[0], "id": "bad", "text": "这种汤可以治疗失眠并给出处方。"}]
    rejected = run_cycle(store, unsafe)
    assert rejected["accepted"] is False
    assert store.queue() == []
    regressed = run_cycle(store, SAFE, baseline_hits=3)
    assert regressed["eval"]["regressed"] is True
    assert store.queue() == []


def test_approve_then_rollback_restores_previous_live(tmp_path: Path):
    store = EvolutionStore(tmp_path)
    run_cycle(store, SAFE)
    published = approve(store, "diet-1", "owner")
    assert published["entries"][0]["status"] == "approved"
    assert online_entries(store)[0]["id"] == "diet-1"
    restored = rollback(store)
    assert restored["entries"] == []
    assert online_entries(store) == []


def test_duplicate_harvest_does_not_queue_twice(tmp_path: Path):
    store = EvolutionStore(tmp_path)
    run_cycle(store, SAFE)
    again = run_cycle(store, SAFE)
    assert again["queued"] == 0
    assert len(store.queue()) == 1


def test_weekly_spec_is_sunday_morning():
    assert WEEKLY == "weekly:SUN@03:00"
    assert weekly_due().weekday() == 6


def test_admin_routes_require_admin_and_keep_pending_off_live(tmp_path: Path, monkeypatch):
    monkeypatch.setenv("RAG_EVOLUTION_DIR", str(tmp_path))
    app = create_app()
    app.dependency_overrides[get_current_admin] = lambda: "owner"
    client = TestClient(app)
    denied = TestClient(create_app()).post("/api/v1/admin/rag-evolution/run")
    assert denied.status_code == 401
    ran = client.post("/api/v1/admin/rag-evolution/run")
    assert ran.status_code == 200
    assert ran.json()["accepted"] is True
    pending = client.get("/api/v1/admin/rag-evolution/pending").json()["entries"]
    assert pending and all(item["status"] == "pending_review" for item in pending)
    assert client.get("/api/v1/admin/rag-evolution/live").json()["entries"] == []
    published = client.post("/api/v1/admin/rag-evolution/approve", json={"entry_id": pending[0]["id"]})
    assert published.status_code == 200
    assert client.get("/api/v1/admin/rag-evolution/live").json()["entries"]
    rolled = client.post("/api/v1/admin/rag-evolution/rollback")
    assert rolled.status_code == 200
    assert client.get("/api/v1/admin/rag-evolution/live").json()["entries"] == []
