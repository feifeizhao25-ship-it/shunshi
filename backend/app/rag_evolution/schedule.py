"""每周日 03:00（上海）跑一轮自进化。只写待审核队列。"""
from __future__ import annotations

import os
from datetime import datetime
from pathlib import Path

from app.self_improve.scheduler import TZ, next_run

from .pipeline import EvolutionStore, run_cycle

WEEKLY = "weekly:SUN@03:00"


def weekly_due(now: datetime | None = None) -> datetime:
    return next_run(WEEKLY, now or datetime.now(TZ))


def run_weekly(directory: Path | None = None) -> dict:
    root = directory or Path(os.environ.get("RAG_EVOLUTION_DIR") or Path(__file__).resolve().parent / "state")
    return run_cycle(EvolutionStore(root))
