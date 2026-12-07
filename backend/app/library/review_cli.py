"""人工审核命令行（只有人会用；定时任务从不调用）。

审核人只读环境变量 LIBRARY_REVIEWER，默认空。命令行传入的名字不会写入。

  python -m app.library.review_cli promote ss-lib-s01
  python -m app.library.review_cli approve ss-lib-001
  python -m app.library.review_cli rollback v3 --note "原因"
每次 promote/approve/update/repeal/rollback 都会在 SHUNSHI_LIBRARY_DIR/releases/ 留一份完整快照（哈希链）。
LIBRARY_PROMOTE_GATE=1 时 approve 必须先通过闸门（默认不强制，避免影响现有流程）。
写回 SHUNSHI_LIBRARY_DIR/reference_entries.json（第一次会从包内文件复制），审计日志 library_review_log.jsonl。
"""

from __future__ import annotations

import argparse
import json
import sys
from datetime import date

from ..library_live import review
from . import releases, store


def _domain_ok():
    try:
        from ..self_improve import library_job

        return library_job.policy().domain_ok
    except Exception:  # noqa: BLE001 — 没有白名单配置时不阻塞，证据分里就少这一项
        return None


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("action", choices=["approve", "update", "confirm", "repeal", "promote", "gate", "releases", "rollback"])
    ap.add_argument("entry_id", nargs="?", default="-")
    ap.add_argument("--reviewer", default="", help="忽略。审核人只读环境变量 LIBRARY_REVIEWER，默认为空。")
    ap.add_argument("--note", default="")
    ap.add_argument("--superseded-by")
    a = ap.parse_args(argv)
    d = store.data_dir()
    d.mkdir(parents=True, exist_ok=True)
    doc = store.load_document()
    st = store.load_state()
    today = date.today()
    log = d / "library_review_log.jsonl"
    snaps = d / "snapshots"
    try:
        if a.action == "releases":
            v = releases.verify(d)
            for r in releases.list_releases(d):
                print(f"v{r['version']} {r['at']} {r['action']} {r['entry_id']} by {r['reviewer']} {r.get('note','')}")
            print("chain " + ("ok" if v["ok"] else "BROKEN: " + "; ".join(v["problems"])))
            return 0 if v["ok"] else 3
        if a.action == "gate":
            from ..self_improve import promote_gate as PG

            cand = next((e for e in store.load_staged() if e["id"] == a.entry_id), None) or next((e for e in doc["entries"] if e["id"] == a.entry_id), None)
            if cand is None:
                raise review.ReviewError("unknown entry")
            others = [e for e in doc["entries"] if e["id"] != a.entry_id]
            r = PG.evaluate(cand, others, today=today, domain_ok=_domain_ok())
            print(json.dumps(r, ensure_ascii=False, indent=1))
            return 0 if r["decision"] == "keep" else 4
        if a.action == "rollback":
            try:
                ver = int(a.entry_id.lstrip("vV"))
                doc = releases.rollback(d, ver, releases.configured_reviewer(), a.note)
            except (ValueError, releases.ReleaseError) as e:
                raise review.ReviewError(str(e)) from e
            (d / "reference_entries.json").write_text(json.dumps(doc, ensure_ascii=False, indent=2), "utf-8")
            review._log(log, {"at": date.today().isoformat(), "action": "rollback", "to": ver, "reviewer": releases.configured_reviewer(), "note": a.note})
            who_now = releases.configured_reviewer()
            print(f"rollback to v{ver}" + (f" by {who_now}" if who_now else ""))
            return 0
        if not releases.list_releases(d):
            releases.record(d, doc, action="baseline", entry_id="-", reviewer=releases.configured_reviewer(), note="第一次审核动作前的工作文档")
        gate_result = None
        if a.action == "approve":
            from ..self_improve import promote_gate as PG

            if PG.enforced():
                cand = next((e for e in doc["entries"] if e["id"] == a.entry_id), None)
                if cand is not None:
                    gate_result = PG.evaluate(cand, [e for e in doc["entries"] if e["id"] != a.entry_id], today=today, domain_ok=_domain_ok())
                    if gate_result["decision"] != "keep":
                        raise review.ReviewError("gate rejected: " + "; ".join(gate_result["reasons"]))
        who = releases.configured_reviewer()
        if a.action == "promote":
            cand = next((e for e in store.load_staged() if e["id"] == a.entry_id), None)
            if cand is None:
                raise review.ReviewError("not in staged area")
            if any(e["id"] == a.entry_id for e in doc["entries"]):
                raise review.ReviewError("already in document")
            promoted = {k: v for k, v in cand.items() if k != "reviewer"}
            promoted["review_status"] = "待审核"
            if who:
                promoted["reviewer"] = who
            doc["entries"].append(promoted)
            review._log(log, {"at": date.today().isoformat(), "action": "promote", "id": a.entry_id, "reviewer": releases.configured_reviewer()})
        elif a.action == "approve":
            review.approve(doc, st, a.entry_id, who, today, snapshots_dir=snaps, log_path=log)
        elif a.action == "update":
            review.update(doc, st, a.entry_id, who, today, a.note, snapshots_dir=snaps, log_path=log)
        elif a.action == "confirm":
            review.confirm_unchanged(doc, st, a.entry_id, who, today, snapshots_dir=snaps, log_path=log)
        else:
            review.repeal(doc, a.entry_id, who, today, note=a.note, superseded_by=a.superseded_by, log_path=log)
    except review.ReviewError as e:
        print(f"error: {e}", file=sys.stderr)
        return 2
    (d / "reference_entries.json").write_text(json.dumps(doc, ensure_ascii=False, indent=2), "utf-8")
    releases.record(d, doc, action=a.action, entry_id=a.entry_id, reviewer=who, note=a.note, gate=gate_result)
    (d / "library_state.json").write_text(json.dumps(st, ensure_ascii=False, indent=1, sort_keys=True), "utf-8")
    print(f"{a.action} {a.entry_id}" + (f" by {who}" if who else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
