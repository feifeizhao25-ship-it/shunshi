"""线上混合检索：中文 Bigram/BM25 + 向量召回 + RRF(k=60) + 权威出处重排 + review_status 严格过滤 + CAG 热点缓存。

只放行已审核通过（review_status == "approved" 或未标记待审核）的权威条目；
任何 pending_review / 待审核 草稿默认物理不可见（仅测试模式显式 include_pending=True 时可见）。
"""
from __future__ import annotations

import math
import os
import re
from typing import Any, Callable, Sequence

from . import aliases, hybrid
from .cag_cache import CagHotCache, get_cag_cache
from .embedder import get_embedder

Reranker = Callable[[str, list[tuple[int, float]]], list[tuple[int, float]]]

RRF_K = 60

_AUTHORITY_MARKERS: tuple[tuple[str, float], ...] = (
    ("国家卫健委", 0.22),
    ("国家卫生健康委员会", 0.22),
    ("国家中医药管理局", 0.20),
    ("国家体育总局", 0.18),
    ("中国营养学会", 0.18),
    ("药食同源", 0.16),
    ("ZYYXH/T157-2009", 0.25),
    ("GB/T 12346-2021", 0.25),
    ("黄帝内经", 0.14),
    ("中华中医药学会", 0.18),
)

_STANDARD_NO_RE = re.compile(
    r"(?:GB(?:/T)?s*d+(?:-d{4})?|ZYYXH/Ts*d+(?:-d{4})?|气功字〔d{4}〕d+号|国卫[一-龥]+〔d{4}〕d+号)",
    re.IGNORECASE,
)

_PENDING_STATUSES = {"pending_review", "待审核", "draft", "rejected", "unreviewed"}


def chinese_bigrams(text: str) -> list[str]:
    """中文双字切分 + 英文/数字词元，兼顾无分词器环境下的高精度词法召回。"""
    if not text:
        return []
    tokens: list[str] = []
    for seg in re.findall(r"[一-鿿]+|[a-zA-Z0-9_/.-]+", text.lower()):
        if re.match(r"^[一-鿿]+$", seg):
            if len(seg) == 1:
                tokens.append(seg)
            else:
                tokens.extend(seg[i : i + 2] for i in range(len(seg) - 1))
        else:
            tokens.append(seg)
    return tokens


def bigram_bm25_scores(query: str, documents: Sequence[str], *, k1: float = 1.5, b: float = 0.75) -> list[tuple[int, float]]:
    """纯本地中文 Bigram BM25 词法打分，返回降序 (doc_idx, score)。"""
    q_tokens = chinese_bigrams(query)
    if not q_tokens or not documents:
        return []
    tokenized_docs = [chinese_bigrams(doc) for doc in documents]
    n_docs = len(tokenized_docs)
    avg_dl = sum(len(d) for d in tokenized_docs) / max(1, n_docs)
    df: dict[str, int] = {}
    for d in tokenized_docs:
        for tok in set(d):
            df[tok] = df.get(tok, 0) + 1

    scores: list[tuple[int, float]] = []
    for idx, doc_tokens in enumerate(tokenized_docs):
        if not doc_tokens:
            continue
        tf: dict[str, int] = {}
        for tok in doc_tokens:
            tf[tok] = tf.get(tok, 0) + 1
        dl = len(doc_tokens)
        total = 0.0
        for tok in q_tokens:
            freq = tf.get(tok, 0)
            if freq <= 0:
                continue
            doc_freq = df.get(tok, 0)
            idf = math.log(1.0 + (n_docs - doc_freq + 0.5) / (doc_freq + 0.5))
            denom = freq + k1 * (1.0 - b + b * dl / max(1.0, avg_dl))
            total += idf * (freq * (k1 + 1.0)) / max(1e-9, denom)
        if total > 0.0:
            scores.append((idx, total))
    scores.sort(key=lambda item: item[1], reverse=True)
    return scores


def rrf_fuse(rankings: Sequence[Sequence[tuple[int, float]]], *, k: int = RRF_K) -> list[tuple[int, float]]:
    """Reciprocal Rank Fusion (k=60)，将词法/语义多路召回稳定融合。"""
    fused: dict[int, float] = {}
    for ranking in rankings:
        for rank, (idx, _score) in enumerate(ranking, start=1):
            fused[idx] = fused.get(idx, 0.0) + 1.0 / (k + rank)
    return sorted(fused.items(), key=lambda item: item[1], reverse=True)


def is_chunk_approved(chunk: Any, *, include_pending: bool = False) -> bool:
    """严格 review_status 门禁：默认屏蔽任何待审核/草稿内容。"""
    if include_pending:
        return True
    status = str(
        getattr(chunk, "review_status", None)
        or (chunk.get("review_status") if isinstance(chunk, dict) else "")
        or ""
    ).strip().lower()
    if not status:
        # 兼容既有已审核主库片段（无 review_status 字段时视为已审核，除非路径/标签显式含 pending_review/待审核）
        source_path = str(
            getattr(chunk, "source_path", None)
            or (chunk.get("source_path") if isinstance(chunk, dict) else "")
            or ""
        ).lower()
        return "pending_review" not in source_path and "待审核" not in source_path
    return status not in _PENDING_STATUSES and status in {"approved", "已审核", "published"}


def _chunk_text(chunk: Any) -> str:
    if isinstance(chunk, dict):
        parts = [
            str(chunk.get("title", "")),
            str(chunk.get("text", "") or chunk.get("content", "")),
            str(chunk.get("source_org", "")),
            str(chunk.get("doc_no", "")),
            str(chunk.get("citation", "")),
        ]
        return " ".join(p for p in parts if p)
    heading = " ".join(getattr(chunk, "heading_path", []) or [])
    text = str(getattr(chunk, "text", "") or getattr(chunk, "content", ""))
    source = str(getattr(chunk, "source", "") or getattr(chunk, "source_org", ""))
    return f"{heading} {text} {source}".strip()


def authority_rerank(
    query: str,
    ranked: list[tuple[int, float]],
    kb=None,
    *,
    include_pending: bool = False,
) -> list[tuple[int, float]]:
    """轻量权威重排：标题重合 + 权威机构加权 + 国标/文号精准命中 + review_status 严格过滤。"""
    if kb is None or not ranked:
        return ranked
    q_standards = {m.group(0).upper() for m in _STANDARD_NO_RE.finditer(query or "")}
    boosted: list[tuple[int, float]] = []
    for idx, score in ranked:
        chunk = kb.chunks[idx]
        if not is_chunk_approved(chunk, include_pending=include_pending):
            continue
        heading = (
            chunk.heading_path[-1]
            if getattr(chunk, "heading_path", None)
            else (chunk.get("title", "") if isinstance(chunk, dict) else "")
        )
        full_text = _chunk_text(chunk)
        bonus = 0.0
        if heading and heading in query:
            bonus += 0.15
        for marker, weight in _AUTHORITY_MARKERS:
            if marker in full_text:
                bonus += weight
                break
        if q_standards:
            doc_standards = {m.group(0).upper() for m in _STANDARD_NO_RE.finditer(full_text)}
            if q_standards & doc_standards:
                bonus += 0.30
        boosted.append((idx, score + bonus))
    boosted.sort(key=lambda item: item[1], reverse=True)
    return boosted


def rewrite_query(query: str, lang: str) -> str:
    """口语改写成知识库用词。展示给用户的原句不变。"""
    if not aliases.enabled():
        return query
    return aliases.expand(query, lang)


def vector_recall(query: str, lang: str, top_k: int) -> list[tuple[int, float]]:
    return [(idx, float(score)) for idx, score in get_embedder(lang).query(query, top_k=top_k)]


def bm25_recall(kb, lang: str, query: str, top_k: int) -> list[tuple[int, float]]:
    return hybrid.index_for(kb, lang).query(query, top_k=top_k)


def lexical_rerank(query: str, ranked: list[tuple[int, float]], kb=None) -> list[tuple[int, float]]:
    """兼容旧接口的默认重排，委托至 authority_rerank。"""
    return authority_rerank(query, ranked, kb=kb, include_pending=False)


def rerank_enabled(env=None) -> bool:
    env = os.environ if env is None else env
    return str(env.get("RAG_RERANK", "1")).strip().lower() not in ("0", "false", "no", "off")


def hybrid_rank_documents(
    query: str,
    documents: Sequence[dict[str, Any]],
    *,
    semantic_scores: Sequence[tuple[int, float]] | None = None,
    include_pending: bool = False,
    cache: CagHotCache[list[tuple[int, float]]] | None = None,
    top_k: int = 5,
) -> list[tuple[int, float]]:
    """独立可测的文档级 Hybrid RAG + RRF(k=60) + 权威重排 + CAG 缓存入口。"""
    cache_key = CagHotCache.normalize_key(f"{query}|pending={include_pending}|k={top_k}", namespace="doc_rag")
    if cache is not None:
        cached = cache.get(cache_key)
        if cached is not None:
            return list(cached)

    class _SimpleKB:
        def __init__(self, chunks: Sequence[dict[str, Any]]) -> None:
            self.chunks = list(chunks)

    kb = _SimpleKB(documents)
    texts = [_chunk_text(doc) for doc in documents]
    lexical = bigram_bm25_scores(query, texts)
    rankings: list[list[tuple[int, float]]] = [lexical]
    if semantic_scores:
        rankings.append(list(semantic_scores))
    fused = rrf_fuse(rankings, k=RRF_K)
    reranked = authority_rerank(query, fused, kb=kb, include_pending=include_pending)[: max(1, top_k)]
    if cache is not None:
        cache.set(cache_key, list(reranked))
    return reranked


def hybrid_rank(
    kb,
    lang: str,
    query: str,
    *,
    reranker: Reranker | None = None,
    include_pending: bool = False,
    use_cache: bool = True,
) -> list[tuple[int, float]]:
    """返回按混合分排序的 (chunk_index, 原始向量分)，接入 CAG 热点缓存与 review_status 门禁。"""
    cache = get_cag_cache()
    cache_key = CagHotCache.normalize_key(f"{query}|pending={include_pending}|n={len(kb.chunks)}", lang=lang)
    if use_cache and reranker is None:
        cached = cache.get(cache_key)
        if cached is not None:
            return list(cached)

    n = len(kb.chunks)
    original = [
        (idx, score)
        for idx, score in vector_recall(query, lang, n)
        if is_chunk_approved(kb.chunks[idx], include_pending=include_pending)
    ]
    original_score = {idx: score for idx, score in original}
    if not hybrid.enabled():
        return original
    rewritten = rewrite_query(query, lang)
    vector = [
        (idx, score)
        for idx, score in vector_recall(rewritten, lang, hybrid.POOL)
        if is_chunk_approved(kb.chunks[idx], include_pending=include_pending)
    ]
    lexical = [
        (idx, score)
        for idx, score in bm25_recall(kb, lang, rewritten, hybrid.POOL)
        if is_chunk_approved(kb.chunks[idx], include_pending=include_pending)
    ]
    bigram_lex = [
        (idx, score)
        for idx, score in bigram_bm25_scores(rewritten, [_chunk_text(c) for c in kb.chunks])[: hybrid.POOL]
        if is_chunk_approved(kb.chunks[idx], include_pending=include_pending)
    ]
    fused = rrf_fuse([original[: hybrid.POOL], vector, lexical, bigram_lex], k=RRF_K)
    if rerank_enabled():
        fused = (
            reranker or (lambda q, rows: authority_rerank(q, rows, kb=kb, include_pending=include_pending))
        )(query, fused)
    seen = {idx for idx, _ in fused}
    tail = [(idx, score) for idx, score in original if idx not in seen]
    ordered = [(idx, original_score.get(idx, 0.0)) for idx, _ in fused] + tail
    if use_cache and reranker is None:
        cache.set(cache_key, list(ordered))
    return ordered
