"""只向生成模型提供已核验、未过期的官方知识片段（国内：中文官方资料；国际：英文官方资料）。

Only verified, unexpired official snippets are given to the model. The international
edition uses verified_global.md (CDC / WHO / NHS); it never cites the Chinese documents.

检索说明：原来只在「前 12 个候选」里挑已核验片段，而已核验片段只有寥寥几条，
几乎总是挤不进前 12，所以 17 次回答 sources 全为空。现在直接在全部片段的得分里挑
已核验的，并要求最低相关度，避免为了凑数附上无关来源。
"""

import json
import re
from datetime import date
from functools import lru_cache
from pathlib import Path

from sklearn.feature_extraction.text import ENGLISH_STOP_WORDS

from .embedder import get_embedder
from .freshness_gate import MIN_RELEVANCE as _GATE_MIN_RELEVANCE
from .freshness_gate import REVISION_NOTICE, edition_of, select_verified
from .knowledge_base import cn_kb, gl_kb

_MANIFEST = Path(__file__).with_name("source_manifest.json")


@lru_cache(maxsize=1)
def knowledge_version() -> str:
    data = json.loads(_MANIFEST.read_text(encoding="utf-8"))
    return str(data.get("knowledge_version") or "")

MIN_RELEVANCE = _GATE_MIN_RELEVANCE  # TF-IDF 余弦相似度下限：低于它的片段不当作来源
# 国内版来源卡。打开评测旧文档后，「每天喝多少水」对同题只有 0.1163，
# 「平衡膳食八项基本原则」对同题约 0.26，报告里无关卡大约 0.10–0.13。
# 低于 0.10 不挂。0.10 到 0.20 必须和标题整段或连续四字重合，避免无关的膳食原则被挂上。
# 0.20 及以上单靠分数挂上。固定 0.30 会把直接命中也丢掉。
CN_SOURCE_CARD_MIN = 0.10
CN_SOURCE_CARD_CLEAR = 0.20


def _cn_card_ok(query: str, chunk, score: float) -> bool:
    if score < CN_SOURCE_CARD_MIN:
        return False
    if score >= CN_SOURCE_CARD_CLEAR:
        return True
    headings = [str(item) for item in (getattr(chunk, "heading_path", None) or []) if len(str(item)) >= 2]
    for heading in headings:
        if heading in query:
            return True
        if len(heading) < 4:
            continue
        for index in range(len(heading) - 3):
            if heading[index:index + 4] in query:
                return True
    return False


def _verified_chunks(lang: str, query: str, top_k: int) -> list[tuple[object, float]]:
    kb = cn_kb if lang == "cn" else gl_kb
    if not kb.loaded or not kb.chunks:
        raise RuntimeError("国内知识库未加载" if lang == "cn" else "International knowledge base not loaded")
    embedder = get_embedder(lang)
    ranked = embedder.query(query, top_k=len(kb.chunks))
    today = date.today()
    picked: list[tuple[object, float]] = []
    for idx, score in ranked:
        if score < MIN_RELEVANCE:
            break
        chunk = kb.chunks[idx]
        meta = chunk.metadata
        if meta.get("evidence_status") != "verified_official":
            continue
        if date.fromisoformat(meta["valid_until"]) < today:
            continue
        if lang != "cn" and not _shares_heading_term(query, chunk):
            continue
        picked.append((chunk, float(score)))
        if len(picked) >= top_k:
            break
    return picked


_EN_WORD = re.compile(r"[a-z]+")


def _stem_en(word: str) -> str:
    for suffix in ("ing", "ly", "ed", "es", "s"):
        if word.endswith(suffix) and len(word) - len(suffix) >= 3:
            return word[: -len(suffix)]
    return word


def _en_terms(text: str) -> set[str]:
    return {_stem_en(w) for w in _EN_WORD.findall(text.lower()) if w not in ENGLISH_STOP_WORDS and len(w) > 2}


def _shares_heading_term(query: str, chunk) -> bool:
    """English sources must be about what was asked: the question has to share a word with the source's own
    headings (for example "sleep", "salt", "activity", "mood"). A TF-IDF hit on a passing word in the body is
    not enough: "plan meals for Ramadan" matched the sleep note only through "avoid large meals before bedtime",
    and "waking at 3am" matched the seasonal-mood note through "try" and "waking times"."""
    headings = " ".join(getattr(chunk, "heading_path", None) or [])
    return bool(_en_terms(query) & _en_terms(headings))


REVIEW_DUE_DAYS = 30  # shown as "review due" once the source expires within this many days


def freshness(valid_until: str, today: date | None = None) -> tuple[str, int]:
    """("current" | "review_due" | "expired", days left). Expired sources are never picked; this keeps the label honest."""
    days = (date.fromisoformat(valid_until) - (today or date.today())).days
    if days < 0:
        return "expired", days
    return ("review_due" if days <= REVIEW_DUE_DAYS else "current"), days


def _details(picked, default_title: str, today: date | None = None, citation_depth: str = "basic") -> list[dict]:
    out = []
    for chunk, score in picked:
        meta = chunk.metadata
        state, days_left = freshness(meta["valid_until"], today)
        item = {
            "chunk_id": chunk.chunk_id,
            "title": chunk.heading_path[-1] if chunk.heading_path else default_title,
            "source_file": meta["source_file"],
            "evidence_status": meta["evidence_status"],
            "reviewed_at": meta["reviewed_at"],
            "valid_until": meta["valid_until"],
            "last_verified_at": meta["reviewed_at"],
            "knowledge_version": meta.get("knowledge_version") or knowledge_version(),
            "freshness": state,
            "days_until_expiry": days_left,
            "relevance": round(score, 4),
            "url": _first_link(chunk.content),
            "principle_only": bool(meta.get("principle_only")),
            "review_status": meta.get("review_status") or "",
            "citation_depth": citation_depth,
            "edition": edition_of(chunk.content, meta),
        }
        if citation_depth == "full":
            item["excerpt"] = chunk.content[:180]
        out.append(item)
    return out


def _first_link(content: str) -> str | None:
    for line in content.splitlines():
        for marker in ("链接：", "Link:"):
            if line.startswith(marker):
                return line[len(marker):].strip() or None
    return None


def _label_cn(item: dict) -> str:
    text = f"{item['title']}｜官方资料已核验｜复核日期 {item['reviewed_at']}"
    if item.get("edition"):
        text += f"｜{item['edition']}版"
    if item["freshness"] == "review_due":
        text += f"｜即将到期，需重新复核（有效期至 {item['valid_until']}）"
    if item["freshness"] == "expired":
        text += "｜复核已到期，不能当作现行唯一依据"
    return text


def _label_en(item: dict) -> str:
    text = f"{item['title']} | Official source, verified | Reviewed {item['reviewed_at']}"
    if item["freshness"] == "review_due":
        text += f" | Review due soon (valid until {item['valid_until']})"
    return text


def verified_cn_context(
    query: str,
    top_k: int = 3,
    citation_depth: str = "basic",
    today: date | None = None,
) -> tuple[str, list[str], list[dict]]:
    picked = select_verified(query, today=today or date.today(), top_k=top_k, lang="cn")
    current = [(chunk, score) for chunk, score in picked["current"] if _cn_card_ok(query, chunk, score)]
    # 复核截止日后，2022 版仍可挂来源卡，但标签写明不能当作现行唯一依据。
    cited = current or [
        (chunk, score) for chunk, score in picked.get("expired_2022") or [] if _cn_card_ok(query, chunk, score)
    ]
    details = _details(cited, "官方健康资料", today=today, citation_depth=citation_depth)
    for item in details:
        item["status"] = "approved" if item.get("evidence_status") == "verified_official" else "pending_review"
        item["sole_basis"] = bool(picked.get("sole_basis")) and item.get("freshness") != "expired"
    labels = [_label_cn(item) for item in details]
    # 来源卡用上面的过滤结果。给模型的上下文仍保留有效期闸门写好的版本说明；
    # 一张卡都没有、也没有到期修订说明时，不再把低相关片段送进去。
    if current or picked["notice"] or picked.get("expired_2022"):
        context = picked["text"]
        if picked["notice"] and context and not context.startswith(REVISION_NOTICE):
            context = picked["notice"] + "\n" + context
    else:
        context = ""
    return context, labels, details


def verified_global_context(query: str, top_k: int = 3, citation_depth: str = "basic") -> tuple[str, list[str], list[dict]]:
    picked = _verified_chunks("gl", query, top_k)
    context = "\n\n".join(chunk.content[:900] for chunk, _ in picked)
    details = _details(picked, "Official health information", citation_depth=citation_depth)
    for item in details:
        item["status"] = "approved" if item.get("evidence_status") == "verified_official" else "pending_review"
    labels = [_label_en(item) for item in details]
    return context, labels, details


_SENTENCE = re.compile(r"[^。！？!?\n]+[。！？!?]?")


def sentence_citations(query: str, details: list[dict], lang: str = "cn") -> list[dict]:
    """句级引用。只输出 status == approved 的已核验条目。"""
    from .knowledge_base import cn_kb, gl_kb, load_knowledge_bases

    load_knowledge_bases()
    kb = cn_kb if lang == "cn" else gl_kb
    by_id = {chunk.chunk_id: chunk for chunk in kb.chunks}
    out = []
    for item in details:
        if item.get("status") != "approved" or item.get("evidence_status") != "verified_official":
            continue
        chunk = by_id.get(item.get("chunk_id"))
        text = chunk.content if chunk is not None else (item.get("excerpt") or "")
        sentence = _best_sentence(query, text)
        if not sentence:
            continue
        out.append({
            "sentence": sentence,
            "source": item.get("title") or "",
            "url": item.get("url"),
            "status": "approved",
            "chunk_id": item.get("chunk_id"),
            "reviewed_at": item.get("reviewed_at"),
            "sole_basis": bool(item.get("sole_basis", True)),
        })
    return out


def _best_sentence(query: str, text: str) -> str:
    sentences = [part.strip() for part in _SENTENCE.findall(text or "") if len(part.strip()) >= 8]
    if not sentences:
        return (text or "").strip()[:80]
    grams = {query[i:i + 2] for i in range(max(0, len(query) - 1))}

    def score(sentence: str) -> int:
        return sum(1 for gram in grams if gram and gram in sentence)

    return max(sentences, key=score)
