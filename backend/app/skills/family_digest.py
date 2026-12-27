"""家庭摘要只列已记下的家人。不写健康结论，也不往外推送。"""
from __future__ import annotations


def digest_lines(members: list | None) -> list[str]:
    people = [item for item in (members or []) if isinstance(item, dict)]
    if not people:
        return ["还没有记下家人。", "这只是名单，不是健康结论。"]
    lines = [f"记下了 {len(people)} 位家人。"]
    for person in people:
        name = str(person.get("name") or "").strip() or "未留名"
        relation = str(person.get("relation") or "").strip()
        lines.append(f"{name}（{relation}）" if relation else name)
    lines.append("可以按这个名单写一句问候。这只是名单，不是健康结论。")
    return lines


def digest_text(members: list | None) -> str:
    return "\n".join(digest_lines(members))
