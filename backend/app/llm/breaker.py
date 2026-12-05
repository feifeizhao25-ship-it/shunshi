"""P0-01：模型调用熔断。开关默认关闭。

环境变量（全部可选）：
- SHUNSHI_LLM_BREAKER_ENABLED         1/true 才开启，默认关闭
- SHUNSHI_LLM_BREAKER_THRESHOLD       连续失败几次后熔断（N），默认 5
- SHUNSHI_LLM_BREAKER_OPEN_SECONDS    熔断后快速失败多久，默认 30

只统计「所有供应商重试用尽后仍是瞬时故障」的请求；401/422 等配置/参数错误不算。
计数在进程内；多进程部署时每个进程各算各的。
每日成本上限：main 上已有 app/llm/cost_cap.py（按用户、按产品、上海时区自然日），本模块不重复实现。
"""
from __future__ import annotations

import logging
import os
import threading
import time

logger = logging.getLogger(__name__)
_TRUE = {"1", "true", "yes", "on"}


def _source(env: dict | None) -> dict:
    return os.environ if env is None else env


def _number(env: dict | None, name: str) -> float | None:
    raw = (_source(env).get(name) or "").strip()
    try:
        value = float(raw) if raw else None
    except ValueError:
        return None
    return value if value is not None and value >= 0 else None


def enabled(env: dict | None = None) -> bool:
    return (_source(env).get("SHUNSHI_LLM_BREAKER_ENABLED") or "").strip().lower() in _TRUE


def settings(env: dict | None = None) -> tuple[int, float]:
    threshold = _number(env, "SHUNSHI_LLM_BREAKER_THRESHOLD")
    window = _number(env, "SHUNSHI_LLM_BREAKER_OPEN_SECONDS")
    return (max(1, int(threshold)) if threshold else 5), (window if window is not None else 30.0)


class CircuitOpen(Exception):
    def __init__(self, retry_after: float):
        super().__init__("model circuit is open")
        self.retry_after = retry_after


class Breaker:
    def __init__(self, clock=time.monotonic):
        self._clock = clock
        self._lock = threading.Lock()
        self._failures = 0
        self._opened_at: float | None = None
        self._trial = False

    def before_call(self, env: dict | None = None) -> None:
        if not enabled(env):
            return
        _, window = settings(env)
        with self._lock:
            if self._opened_at is None:
                return
            elapsed = self._clock() - self._opened_at
            if elapsed < window:
                raise CircuitOpen(window - elapsed)
            if self._trial:  # 半开：同一时刻只放一个试探请求
                raise CircuitOpen(1.0)
            self._trial = True

    def success(self) -> None:
        with self._lock:
            self._failures, self._opened_at, self._trial = 0, None, False

    def failure(self, env: dict | None = None) -> None:
        if not enabled(env):
            return
        threshold, _ = settings(env)
        with self._lock:
            self._failures += 1
            self._trial = False
            if self._failures >= threshold:
                if self._opened_at is None:
                    logger.warning("model circuit opened after %d consecutive failures", self._failures)
                self._opened_at = self._clock()

    def release_trial(self) -> None:
        with self._lock:
            self._trial = False


breaker = Breaker()
