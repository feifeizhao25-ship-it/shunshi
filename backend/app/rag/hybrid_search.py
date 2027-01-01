"""线上混合检索：查询改写 + BM25 + 向量召回 + 可替换的重排接口。

向量一路默认用现有 TF-IDF 向量（本地、不联网）。重排接口默认按标题与问句重合加分，
不加载外部模型。RAG_HYBRID=0 时退回纯向量排序。
只返回调用方已经判定为可检索的候选；本模块自己不放行 pending_review。
"""
from __future__ import annotations

import os
from typing import Callable

from . import aliases, hybrid
from .embedder import get_embedder

Reranker = Callable[[str, list[tuple[int, float]]], list[tuple[int, float]]]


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
    """默认重排：标题整段出现在问句里时提前。接口保持 (idx, score) 列表。"""
    if kb is None or not ranked:
        return ranked
    boosted = []
    for idx, score in ranked:
        chunk = kb.chunks[idx]
        heading = chunk.heading_path[-1] if chunk.heading_path else ""
        bonus = 0.15 if heading and heading in query else 0.0
        boosted.append((idx, score + bonus))
    boosted.sort(key=lambda item: item[1], reverse=True)
    return boosted


def rerank_enabled(env=None) -> bool:
    env = os.environ if env is None else env
    return str(env.get("RAG_RERANK", "1")).strip().lower() not in ("0", "false", "no", "off")


def hybrid_rank(kb, lang: str, query: str, *, reranker: Reranker | None = None) -> list[tuple[int, float]]:
    """返回按混合分排序的 (chunk_index, 原始向量分)。

    原始向量分留给来源卡门槛；排序名次来自改写后的 BM25、向量与重排。
    """
    n = len(kb.chunks)
    original = vector_recall(query, lang, n)
    original_score = {idx: score for idx, score in original}
    if not hybrid.enabled():
        return original
    rewritten = rewrite_query(query, lang)
    vector = vector_recall(rewritten, lang, hybrid.POOL)
    lexical = bm25_recall(kb, lang, rewritten, hybrid.POOL)
    fused = hybrid.rrf([original[: hybrid.POOL], vector, lexical])
    if rerank_enabled():
        fused = (reranker or (lambda q, rows: lexical_rerank(q, rows, kb)))(query, fused)
    # 没进融合池的片段仍按原向量分接在后面，避免门槛过滤时漏掉。
    seen = {idx for idx, _ in fused}
    tail = [(idx, score) for idx, score in original if idx not in seen]
    ordered = [(idx, original_score.get(idx, 0.0)) for idx, _ in fused] + tail
    return ordered
