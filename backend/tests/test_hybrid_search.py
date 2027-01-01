"""混合检索：改写、双路召回、重排，以及待审核条目不得进入引用。"""
from datetime import date

from app.rag.evidence import sentence_citations, verified_cn_context
from app.rag.hybrid_search import rewrite_query
from app.rag.knowledge_base import load_knowledge_bases


def test_rewrite_keeps_original_and_adds_written_terms():
    rewritten = rewrite_query("晚上睡不着", "cn")
    assert rewritten.startswith("晚上睡不着")
    assert "失眠" in rewritten


def test_citations_are_approved_sentences_only():
    load_knowledge_bases(force=True)
    _context, _labels, details = verified_cn_context(
        "怎样做到食物多样、少盐少油的平衡膳食？",
        today=date(2026, 11, 13),
    )
    citations = sentence_citations("怎样做到食物多样、少盐少油的平衡膳食？", details)
    assert citations
    assert all(item["status"] == "approved" and item["sentence"] for item in citations)
    blocked = sentence_citations("平衡膳食", [{
        "status": "pending_review",
        "evidence_status": "pending_review",
        "chunk_id": "x",
        "title": "待审核",
    }])
    assert blocked == []
