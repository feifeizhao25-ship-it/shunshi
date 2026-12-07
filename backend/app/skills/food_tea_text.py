"""食疗茶饮对外文字。不保留剂量和处方说法。"""
from __future__ import annotations

import re

_DOSAGE = re.compile(
    r"剂量|处方|方剂|克数|毫升|每日|每次|遵医嘱|(?<!\d)\d+\s*(?:克|g|毫升|ml|片|粒)"
)


def without_dosage_language(text: str) -> str:
    kept = [line for line in text.splitlines() if line.strip() and not _DOSAGE.search(line)]
    return "\n".join(kept).strip()
