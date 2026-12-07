"""模型答完之后核对语言。国内要有中文，国际不能把中文直接给用户。对不上就换成固定的一句，不再调用模型。"""
from __future__ import annotations

import re

_CJK = re.compile(r"[\u4e00-\u9fff]")
ZH_FALLBACK = "这次没有生成中文内容，请再试一次。"
EN_FALLBACK = "This answer was not in English. Please try again."


def fit_model_text(text: str, *, chinese: bool) -> str:
    body = (text or "").strip()
    if not body:
        return body
    has_cjk = bool(_CJK.search(body))
    if chinese and not has_cjk:
        return ZH_FALLBACK
    if not chinese and has_cjk:
        return EN_FALLBACK
    return body
