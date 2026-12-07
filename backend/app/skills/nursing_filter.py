"""哺乳期不展示麦冬、地黄。其它情况仍可出现这两个名字，供反向核对。"""
from __future__ import annotations

NURSING_HIDDEN = ("麦冬", "地黄")


def is_nursing(constraints: list[str] | None) -> bool:
    return any("哺乳" in str(item) for item in (constraints or []))


def hide_nursing_herbs(text: str, *, nursing: bool) -> str:
    if not nursing:
        return text
    for name in NURSING_HIDDEN:
        text = text.replace(name, "")
    return text
