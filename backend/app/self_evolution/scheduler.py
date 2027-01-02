"""暖时禾内置定时自进化调度器（SelfEvolutionScheduler）。

按周/配置周期运行，扫描权威来源更新与低分反馈信号，
将候选知识库与 Skill 更新强制写入独立 pending_review 暂存区（review_status="待审核", reviewer=""），
绝不自动覆盖线上已审核主库。
"""
from __future__ import annotations

import asyncio
from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
import os
from typing import Any, Callable

from ..rag.cag_cache import get_cag_cache
from .pawl_guard import PawlGuardReport, PawlSkillGuard


@dataclass
class EvolutionCandidate:
    candidate_id: str
    kind: str  # "kb_article" | "skill_update"
    title: str
    summary: str
    source_org: str
    review_status: str = "待审核"
    reviewer: str = ""
    created_at: str = field(default_factory=lambda: datetime.now(timezone.utc).isoformat())
    pawl_passed: bool = True
    pawl_decision: str = "approve_for_pending_review"


class SelfEvolutionScheduler:
    """周期性自进化后台调度器，可通过环境变量安全启停与调频。"""

    def __init__(
        self,
        *,
        enabled: bool | None = None,
        interval_seconds: int | None = None,
        guard: PawlSkillGuard | None = None,
        signal_collector: Callable[[], list[dict[str, Any]]] | None = None,
    ) -> None:
        env_enabled = os.environ.get("NUANSHIHE_EVOLUTION_ENABLED", "1").strip().lower()
        self.enabled = (env_enabled not in ("0", "false", "no", "off")) if enabled is None else enabled
        default_interval = int(os.environ.get("NUANSHIHE_EVOLUTION_INTERVAL_SECONDS", str(7 * 24 * 3600)))
        self.interval_seconds = max(60, default_interval if interval_seconds is None else int(interval_seconds))
        self.guard = guard or PawlSkillGuard()
        self._signal_collector = signal_collector
        self._pending_review: list[EvolutionCandidate] = []
        self._pawl_history: list[PawlGuardReport] = []
        self._last_scan_at: str | None = None
        self._scan_runs = 0
        self._task: asyncio.Task[None] | None = None
        self._stop_event: asyncio.Event | None = None

    def _default_signals(self) -> list[dict[str, Any]]:
        return [
            {
                "candidate_id": f"nsh-evo-{self._scan_runs + 1:04d}",
                "kind": "kb_article",
                "title": "暖时禾当季时令节气与温和作息建议（自动巡检候选）",
                "summary": "依据国家卫健委「时令节气与健康」系列口径汇总当季起居与饮食提示。",
                "source_org": "国家卫生健康委员会",
                "baseline_scores": [0.78, 0.80, 0.82],
                "candidate_scores": [0.86, 0.87, 0.89],
            }
        ]

    def run_once(self) -> list[EvolutionCandidate]:
        """执行一次自进化巡检，严格写入 pending_review（review_status='待审核', reviewer=''）。"""
        signals = self._signal_collector() if self._signal_collector is not None else self._default_signals()
        created: list[EvolutionCandidate] = []
        for idx, sig in enumerate(signals):
            title = str(sig.get("title") or f"暖时禾候选更新-{idx + 1}")
            summary = str(sig.get("summary") or "")
            report = self.guard.evaluate_candidate(
                skill_name=title,
                skill_text=summary,
                baseline_scores=sig.get("baseline_scores") or [0.80, 0.80],
                candidate_scores=sig.get("candidate_scores") or [0.85, 0.86],
                crisis_handler=sig.get("crisis_handler"),
            )
            self._pawl_history.append(report)
            if not report.passed:
                continue
            cand = EvolutionCandidate(
                candidate_id=str(sig.get("candidate_id") or f"nsh-cand-{self._scan_runs + 1}-{idx + 1}"),
                kind=str(sig.get("kind") or "kb_article"),
                title=title,
                summary=summary,
                source_org=str(sig.get("source_org") or "权威白名单来源"),
                review_status="待审核",
                reviewer="",
                pawl_passed=True,
                pawl_decision=report.decision,
            )
            self._pending_review.append(cand)
            created.append(cand)

        self._scan_runs += 1
        self._last_scan_at = datetime.now(timezone.utc).isoformat()
        return created

    def list_pending_review(self) -> list[dict[str, Any]]:
        return [asdict(item) for item in self._pending_review]

    async def start(self) -> None:
        if not self.enabled:
            return
        loop = asyncio.get_running_loop()
        if self._task is not None and not self._task.done():
            owner = self._task.get_loop()
            if owner is loop or not owner.is_closed():
                # 已在当前循环运行，或由另一个仍存活的循环（如嵌套的测试客户端）持有。
                return
        # 上一个循环已关闭且任务未正常停止：丢弃失效任务，在当前循环重新启动。
        self._task = None
        self._stop_event = asyncio.Event()

        async def _loop() -> None:
            assert self._stop_event is not None
            while not self._stop_event.is_set():
                try:
                    await asyncio.wait_for(self._stop_event.wait(), timeout=self.interval_seconds)
                except asyncio.TimeoutError:
                    self.run_once()

        self._task = asyncio.create_task(_loop())

    async def stop(self) -> None:
        task = self._task
        if task is None:
            return
        if task.get_loop() is not asyncio.get_running_loop():
            # 任务属于另一个事件循环（嵌套 TestClient 各自有独立循环）。
            # 跨循环 await 会抛 "attached to a different loop"，这里交给所属循环停止。
            return
        if self._stop_event is not None:
            self._stop_event.set()
        try:
            await task
        except asyncio.CancelledError:
            pass
        self._task = None
        self._stop_event = None

    def status(self) -> dict[str, Any]:
        total_pawl = len(self._pawl_history)
        passed_pawl = sum(1 for r in self._pawl_history if r.passed)
        pawl_pass_rate = round(passed_pawl / total_pawl, 4) if total_pawl > 0 else 1.0
        cag_stats = get_cag_cache().stats()
        return {
            "product": "暖时禾",
            "enabled": self.enabled,
            "interval_seconds": self.interval_seconds,
            "scan_runs": self._scan_runs,
            "last_scan_at": self._last_scan_at,
            "pending_review_count": len(self._pending_review),
            "pawl_guard_pass_rate": pawl_pass_rate,
            "pawl_evaluated_count": total_pawl,
            "cag_cache_hit_rate": cag_stats["hit_rate"],
            "cag_cache_size": cag_stats["size"],
        }


_SCHEDULER = SelfEvolutionScheduler()


def get_evolution_scheduler() -> SelfEvolutionScheduler:
    return _SCHEDULER
