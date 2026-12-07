"""家庭摘要只列已记下的姓名和关系。定时记录留在本地，不外发，不调用模型。"""
from __future__ import annotations

from datetime import datetime, timezone


def family_digest(members: list | None, *, now: datetime | None = None) -> dict:
    lines = []
    for member in members or []:
        if not isinstance(member, dict):
            continue
        name = str(member.get("name") or member.get("member_name") or "").strip()
        relation = str(member.get("relation") or "").strip()
        if not name:
            continue
        lines.append(f"{name}（{relation}）" if relation else name)
    if lines:
        text = "已记下的家人：" + "、".join(lines) + "。这是名单，不是健康结论。"
    else:
        text = "还没有记下家人。这是名单，不是健康结论。"
    moment = now or datetime.now(timezone.utc)
    return {
        "text": text,
        "channel": "in_app",
        "pushed": False,
        "review_status": "待审核",
        "recorded_at": moment.isoformat(),
    }
