"""暖时禾 CAG (Cache-Augmented Generation) 热点缓存：LRU + TTL，零额外大模型 Token 消耗。"""
from __future__ import annotations

from collections import OrderedDict
from dataclasses import dataclass
import threading
import time
from typing import Any, Generic, TypeVar

T = TypeVar("T")


@dataclass
class _CacheEntry(Generic[T]):
    value: T
    expires_at: float
    created_at: float


class CagHotCache(Generic[T]):
    """线程安全的内存 LRU + TTL 热点缓存，用于节气/体质/食养高频问答零 Token 命中。"""

    def __init__(self, max_size: int = 256, ttl_seconds: float = 1800.0) -> None:
        self.max_size = max(1, int(max_size))
        self.ttl_seconds = max(1.0, float(ttl_seconds))
        self._lock = threading.RLock()
        self._store: OrderedDict[str, _CacheEntry[T]] = OrderedDict()
        self._hits = 0
        self._misses = 0
        self._evictions = 0

    @staticmethod
    def normalize_key(query: str, lang: str = "zh-CN", namespace: str = "rag") -> str:
        cleaned = " ".join((query or "").strip().lower().split())
        return f"{namespace}:{lang}:{cleaned}"

    def get(self, key: str, *, now: float | None = None) -> T | None:
        ts = time.monotonic() if now is None else now
        with self._lock:
            entry = self._store.get(key)
            if entry is None:
                self._misses += 1
                return None
            if entry.expires_at <= ts:
                self._store.pop(key, None)
                self._misses += 1
                return None
            self._store.move_to_end(key)
            self._hits += 1
            return entry.value

    def set(self, key: str, value: T, *, ttl_seconds: float | None = None, now: float | None = None) -> None:
        ts = time.monotonic() if now is None else now
        ttl = self.ttl_seconds if ttl_seconds is None else max(1.0, float(ttl_seconds))
        with self._lock:
            if key in self._store:
                self._store.move_to_end(key)
            self._store[key] = _CacheEntry(value=value, expires_at=ts + ttl, created_at=ts)
            while len(self._store) > self.max_size:
                self._store.popitem(last=False)
                self._evictions += 1

    def invalidate(self, key: str | None = None) -> None:
        with self._lock:
            if key is None:
                self._store.clear()
            else:
                self._store.pop(key, None)

    def stats(self) -> dict[str, Any]:
        with self._lock:
            total = self._hits + self._misses
            hit_rate = round(self._hits / total, 4) if total > 0 else 0.0
            return {
                "size": len(self._store),
                "max_size": self.max_size,
                "ttl_seconds": self.ttl_seconds,
                "hits": self._hits,
                "misses": self._misses,
                "evictions": self._evictions,
                "hit_rate": hit_rate,
            }


_DEFAULT_CAG_CACHE: CagHotCache[Any] = CagHotCache(max_size=512, ttl_seconds=1800.0)


def get_cag_cache() -> CagHotCache[Any]:
    return _DEFAULT_CAG_CACHE
