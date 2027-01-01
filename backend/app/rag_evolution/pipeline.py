"""食养知识自进化流水线。

每周或管理端触发：白名单采集 → 清洗去重切片 → 生成待审条目与技能差异 →
离线评测，退化则拒收 → 只写入 pending_review。发布和回滚由管理端显式调用。
不改安全拦截，不把未审核内容送进线上检索。
"""
from __future__ import annotations

import hashlib
import json
import re
from datetime import date, datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent
WHITELIST = ROOT / "whitelist.json"
_UNSAFE = re.compile(r"治疗|治愈|诊断|处方|疗效|根治")
_SENTENCE = re.compile(r"[^。！？!?\n]+[。！？!?]?")


def _now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def _hash(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()[:16]


class EvolutionStore:
    def __init__(self, directory: Path):
        self.directory = Path(directory)
        self.directory.mkdir(parents=True, exist_ok=True)
        self.queue_path = self.directory / "pending_review.json"
        self.live_path = self.directory / "approved.json"
        self.history_path = self.directory / "history.json"

    def _read(self, path: Path, default):
        if not path.exists():
            return default
        return json.loads(path.read_text(encoding="utf-8"))

    def _write(self, path: Path, payload) -> None:
        path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")

    def queue(self) -> list[dict]:
        return self._read(self.queue_path, [])

    def live(self) -> dict:
        return self._read(self.live_path, {"version": "rag-live@0", "entries": [], "skills": []})

    def history(self) -> list[dict]:
        return self._read(self.history_path, [])


def load_whitelist(path: Path | None = None) -> list[dict]:
    data = json.loads((path or WHITELIST).read_text(encoding="utf-8"))
    return list(data.get("sources") or [])


def clean_text(text: str) -> str:
    text = re.sub(r"<[^>]+>", "", text or "")
    return re.sub(r"\s+", " ", text).strip()


def slice_sentences(text: str) -> list[str]:
    return [part.strip() for part in _SENTENCE.findall(text) if len(part.strip()) >= 8]


def safety_ok(text: str) -> bool:
    return _UNSAFE.search(text or "") is None


def evaluate(entries: list[dict], baseline_hits: int) -> dict:
    """离线评测：条目必须安全，且可引用句数不能低于基线。"""
    safe = all(safety_ok(item.get("text", "")) and item.get("status") == "pending_review" for item in entries)
    hits = sum(1 for item in entries if item.get("sentences"))
    return {
        "safe": safe,
        "hits": hits,
        "baseline_hits": baseline_hits,
        "regressed": hits < baseline_hits,
        "passed": safe and hits >= baseline_hits,
    }


def run_cycle(store: EvolutionStore, sources: list[dict] | None = None, *, baseline_hits: int = 0) -> dict:
    """跑一轮。通过评测的增量只进入 pending_review，不改 live。"""
    sources = sources if sources is not None else load_whitelist()
    live = store.live()
    known = {_hash(item.get("text", "")) for item in live.get("entries", [])}
    known.update(_hash(item.get("text", "")) for item in store.queue())
    drafted = []
    seen = set()
    rejected_unsafe = 0
    for source in sources:
        text = clean_text(source.get("text", ""))
        digest = _hash(text)
        if not text or digest in known or digest in seen:
            continue
        if not safety_ok(text):
            rejected_unsafe += 1
            continue
        seen.add(digest)
        drafted.append({
            "id": source.get("id") or digest,
            "title": source.get("title") or "",
            "publisher": source.get("publisher") or "",
            "url": source.get("url") or "",
            "text": text,
            "sentences": slice_sentences(text),
            "content_hash": digest,
            "status": "pending_review",
            "version": f"rag-draft@{date.today().isoformat()}",
            "created_at": _now(),
        })
    report = evaluate(drafted, baseline_hits)
    if rejected_unsafe:
        report["safe"] = False
        report["passed"] = False
        report["rejected_unsafe"] = rejected_unsafe
    if not report["passed"]:
        return {"accepted": False, "queued": 0, "eval": report, "skills_diff": {"added": [], "removed": []}}
    queue = store.queue()
    queue.extend(drafted)
    store._write(store.queue_path, queue)
    skills_diff = {
        "added": [item["id"] for item in drafted],
        "removed": [],
        "isolated_version": drafted[0]["version"] if drafted else live.get("version"),
    }
    return {"accepted": True, "queued": len(drafted), "eval": report, "skills_diff": skills_diff}


def approve(store: EvolutionStore, entry_id: str, reviewer: str) -> dict:
    if not reviewer:
        raise ValueError("reviewer_required")
    queue = store.queue()
    chosen = next((item for item in queue if item["id"] == entry_id), None)
    if chosen is None:
        raise KeyError(entry_id)
    if chosen.get("status") != "pending_review" or not safety_ok(chosen.get("text", "")):
        raise ValueError("not_publishable")
    live = store.live()
    history = store.history()
    history.append({"saved_at": _now(), "live": live})
    published = dict(chosen)
    published["status"] = "approved"
    published["reviewer"] = reviewer
    published["reviewed_at"] = date.today().isoformat()
    live_entries = [item for item in live.get("entries", []) if item.get("id") != entry_id]
    live_entries.append(published)
    live = {
        "version": f"rag-live@{date.today().isoformat()}",
        "entries": live_entries,
        "skills": sorted({*(live.get("skills") or []), entry_id}),
    }
    store._write(store.history_path, history)
    store._write(store.live_path, live)
    store._write(store.queue_path, [item for item in queue if item["id"] != entry_id])
    return live


def rollback(store: EvolutionStore) -> dict:
    history = store.history()
    if not history:
        raise ValueError("nothing_to_rollback")
    previous = history.pop()
    store._write(store.history_path, history)
    store._write(store.live_path, previous["live"])
    return previous["live"]


def online_entries(store: EvolutionStore) -> list[dict]:
    """线上检索只拿 approved。待审核队列不在这里返回。"""
    return [item for item in store.live().get("entries", []) if item.get("status") == "approved"]
