"""暖时禾 Figma 编排级结构化卡片输出协议与容错解析器。

统一输出 schema：
- headline: 一句话核心结论
- summary_tags: 3-4 个可扫读标签
- sections: [{icon, title, bullets}]
- citations: 权威出处列表
- disclaimer: 适用边界与非医疗诊断提示
"""
from __future__ import annotations

import json
import re
from typing import Any


DEFAULT_DISCLAIMER = "以上内容为暖时禾节气养生与生活调理参考，不替代执业医师面诊或医疗诊断。"


def build_structured_card(
    *,
    headline: str,
    summary_tags: list[str] | None = None,
    sections: list[dict[str, Any]] | None = None,
    citations: list[str] | None = None,
    disclaimer: str = DEFAULT_DISCLAIMER,
) -> dict[str, Any]:
    clean_tags = [str(t).strip() for t in (summary_tags or []) if str(t).strip()][:4]
    clean_sections: list[dict[str, Any]] = []
    for sec in sections or []:
        title = str(sec.get("title") or "").strip()
        icon = str(sec.get("icon") or "leaf").strip()
        bullets = [str(b).strip() for b in (sec.get("bullets") or []) if str(b).strip()][:5]
        if title or bullets:
            clean_sections.append({"icon": icon, "title": title or "调理要点", "bullets": bullets})
    clean_citations = [str(c).strip() for c in (citations or []) if str(c).strip()]
    return {
        "schema_version": "card.v1",
        "headline": (headline or "节气调理建议").strip(),
        "summary_tags": clean_tags,
        "sections": clean_sections,
        "citations": clean_citations,
        "disclaimer": (disclaimer or DEFAULT_DISCLAIMER).strip(),
    }


def parse_structured_card(raw_text: str, *, fallback_citations: list[str] | None = None) -> dict[str, Any]:
    """容错解析模型输出：支持 JSON 卡片直出，也支持将纯文本安全切分为结构化卡片，杜绝纯文本墙。"""
    text = (raw_text or "").strip()
    if text:
        # 尝试提取 JSON 代码块或直接 JSON
        json_match = re.search(r"\{[\s\S]*\}", text)
        if json_match:
            try:
                parsed = json.loads(json_match.group(0))
                if isinstance(parsed, dict) and parsed.get("headline"):
                    return build_structured_card(
                        headline=str(parsed.get("headline", "")),
                        summary_tags=list(parsed.get("summary_tags") or []),
                        sections=list(parsed.get("sections") or []),
                        citations=list(parsed.get("citations") or fallback_citations or []),
                        disclaimer=str(parsed.get("disclaimer") or DEFAULT_DISCLAIMER),
                    )
            except (json.JSONDecodeError, TypeError, ValueError):
                pass

    lines = [ln.strip(" -*•\t") for ln in text.splitlines() if ln.strip()]
    headline = lines[0][:48] if lines else "暖时禾节气调理建议"
    bullets = lines[1:6] if len(lines) > 1 else ([lines[0]] if lines else ["保持规律作息与温和饮食"])
    return build_structured_card(
        headline=headline,
        summary_tags=["节气调养", "温和循序"],
        sections=[{"icon": "sparkle", "title": "今日行动要点", "bullets": bullets}],
        citations=list(fallback_citations or []),
        disclaimer=DEFAULT_DISCLAIMER,
    )
