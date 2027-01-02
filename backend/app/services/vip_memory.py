"""暖时禾 P3 VIP 私域长期记忆服务（mem0 风格）。

支持：长期体质档案、节气作息规律、饮食禁忌、家庭成员偏好的增/查/总结注入/一键遗忘/导出。
严格区分普通用户与 VIP 权限；绝不硬编码未经批准的最终商业定价（任何档位说明标注「草稿，待主人定」）。
"""
from __future__ import annotations

from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
import threading
import uuid
from typing import Any

VIP_ALLOWED_TIERS = {"vip", "plus", "pro", "family_vip"}
VALID_CATEGORIES = {"constitution", "solar_routine", "dietary_taboo", "family_profile"}


class VipPermissionError(PermissionError):
    """非 VIP 用户访问私域长记忆时抛出。"""


@dataclass
class VipMemoryRecord:
    memory_id: str
    user_id: str
    category: str
    content: str
    tags: list[str] = field(default_factory=list)
    created_at: str = field(default_factory=lambda: datetime.now(timezone.utc).isoformat())


class VipMemoryService:
    """用户级 VIP 私域长期记忆存储与检索抽象。"""

    def __init__(self) -> None:
        self._lock = threading.RLock()
        self._records: dict[str, list[VipMemoryRecord]] = {}

    @staticmethod
    def ensure_vip(tier: str) -> None:
        if (tier or "free").strip().lower() not in VIP_ALLOWED_TIERS:
            raise VipPermissionError(
                "私域长期记忆为暖时禾 VIP 专属体验（档位与定价方案：草稿，待主人定）。"
            )

    def add_memory(
        self,
        *,
        user_id: str,
        tier: str,
        category: str,
        content: str,
        tags: list[str] | None = None,
    ) -> dict[str, Any]:
        self.ensure_vip(tier)
        cat = category if category in VALID_CATEGORIES else "constitution"
        clean_content = (content or "").strip()
        if not clean_content:
            raise ValueError("记忆内容不能为空")
        record = VipMemoryRecord(
            memory_id=f"mem-{uuid.uuid4().hex[:12]}",
            user_id=user_id,
            category=cat,
            content=clean_content,
            tags=[str(t).strip() for t in (tags or []) if str(t).strip()][:6],
        )
        with self._lock:
            self._records.setdefault(user_id, []).append(record)
        return asdict(record)

    def search_memories(
        self,
        *,
        user_id: str,
        tier: str,
        query: str = "",
        category: str | None = None,
        limit: int = 10,
    ) -> list[dict[str, Any]]:
        self.ensure_vip(tier)
        q = (query or "").strip().lower()
        with self._lock:
            items = list(self._records.get(user_id, []))
        if category:
            items = [it for it in items if it.category == category]
        if q:
            items = [
                it
                for it in items
                if q in it.content.lower() or any(q in t.lower() for t in it.tags) or q in it.category.lower()
            ]
        return [asdict(it) for it in items[-max(1, limit) :]]

    def summarize_for_prompt(self, *, user_id: str, tier: str, max_items: int = 6) -> str:
        """生成可安全注入 AI System Prompt 的精简私域记忆摘要。"""
        self.ensure_vip(tier)
        items = self.search_memories(user_id=user_id, tier=tier, limit=max_items)
        if not items:
            return ""
        lines = [f"- [{it['category']}] {it['content']}" for it in items]
        return "【暖时禾 VIP 长期调理档案】\n" + "\n".join(lines)

    def forget_all(self, *, user_id: str, tier: str) -> int:
        """一键彻底遗忘该用户全部私域记忆。"""
        self.ensure_vip(tier)
        with self._lock:
            removed = len(self._records.pop(user_id, []))
        return removed

    def export_memories(self, *, user_id: str, tier: str) -> dict[str, Any]:
        """导出用户私域长期调理档案（支持结构化 JSON 与深度卡片摘要）。"""
        self.ensure_vip(tier)
        items = self.search_memories(user_id=user_id, tier=tier, limit=200)
        return {
            "product": "暖时禾",
            "user_id": user_id,
            "exported_at": datetime.now(timezone.utc).isoformat(),
            "count": len(items),
            "pricing_notice": "草稿，待主人定",
            "memories": items,
        }


_VIP_MEMORY_SERVICE = VipMemoryService()


def get_vip_memory_service() -> VipMemoryService:
    return _VIP_MEMORY_SERVICE
