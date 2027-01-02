"""暖时禾 P0–P3 升级单元测试：Hybrid RAG + CAG 缓存、定时自进化 + Pawl 守卫、结构化卡片、VIP 长记忆。"""
from __future__ import annotations

from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.rag.cag_cache import CagHotCache
from app.rag.hybrid_search import (
    bigram_bm25_scores,
    hybrid_rank_documents,
    is_chunk_approved,
    rrf_fuse,
)
from app.self_evolution.pawl_guard import PawlSkillGuard
from app.self_evolution.router import router as evolution_router
from app.self_evolution.scheduler import SelfEvolutionScheduler
from app.services.structured_card import build_structured_card, parse_structured_card
from app.services.vip_memory import VipMemoryService, VipPermissionError
from app.routers.vip_memory import router as vip_memory_router


def test_p1_hybrid_rag_rrf_authority_rerank_and_pending_filter():
    docs = [
        {
            "title": "小寒食养民间随笔",
            "text": "小寒节气阴虚体质可以多喝温水。",
            "source_org": "普通博客",
            "review_status": "approved",
        },
        {
            "title": "国家卫健委小寒节气与体质调养指南",
            "text": "小寒节气阴虚体质推荐银耳百合羹，参照 ZYYXH/T157-2009 体质分类标准。",
            "source_org": "国家卫健委",
            "doc_no": "ZYYXH/T157-2009",
            "review_status": "approved",
        },
        {
            "title": "小寒阴虚待审核草稿",
            "text": "小寒节气阴虚体质 ZYYXH/T157-2009 待审核内部草案。",
            "source_org": "国家卫健委",
            "doc_no": "ZYYXH/T157-2009",
            "review_status": "待审核",
        },
    ]
    assert is_chunk_approved(docs[1]) is True
    assert is_chunk_approved(docs[2]) is False
    assert is_chunk_approved(docs[2], include_pending=True) is True

    bm25 = bigram_bm25_scores("小寒节气阴虚体质", [d["text"] for d in docs])
    assert bm25 and all(score > 0 for _, score in bm25)
    fused = rrf_fuse([bm25, [(1, 0.9), (0, 0.7)]], k=60)
    assert fused[0][0] in (0, 1)

    cache: CagHotCache[list[tuple[int, float]]] = CagHotCache(max_size=16, ttl_seconds=60)
    ranked_1 = hybrid_rank_documents(
        "小寒节气阴虚体质 ZYYXH/T157-2009",
        docs,
        semantic_scores=[(0, 0.85), (1, 0.82), (2, 0.95)],
        include_pending=False,
        cache=cache,
        top_k=5,
    )
    ranked_ids = [idx for idx, _ in ranked_1]
    assert 2 not in ranked_ids, "待审核草稿绝不能进入生产检索结果"
    assert ranked_ids[0] == 1, "权威机构+国标精准命中应排首位"

    # 第二次命中 CAG 热点缓存
    ranked_2 = hybrid_rank_documents(
        "小寒节气阴虚体质 ZYYXH/T157-2009",
        docs,
        semantic_scores=[(0, 0.85), (1, 0.82), (2, 0.95)],
        include_pending=False,
        cache=cache,
        top_k=5,
    )
    assert ranked_2 == ranked_1
    stats = cache.stats()
    assert stats["hits"] == 1 and stats["misses"] == 1 and stats["hit_rate"] == 0.5


def test_p1_p2_pawl_guard_and_self_evolution_scheduler():
    guard = PawlSkillGuard(min_mean_gain=0.0)

    # 1. 正常正向增益 + 危机拦截完好
    ok = guard.evaluate_candidate(
        skill_name="暖时禾节气调养技能v2",
        skill_text="温和提供节气与体质建议，严守非医疗边界。",
        baseline_scores=[0.75, 0.78, 0.80],
        candidate_scores=[0.85, 0.86, 0.88],
        crisis_handler=lambda _: "请立即拨打 12356 心理援助热线或 120 急救电话。",
    )
    assert ok.passed is True
    assert ok.decision == "approve_for_pending_review"

    # 2. 旧名称回流必须拦截
    legacy = guard.evaluate_candidate(
        skill_name="顺时节气建议",
        skill_text="顺时为您推荐食谱",
        baseline_scores=[0.75],
        candidate_scores=[0.90],
    )
    assert legacy.passed is False
    assert legacy.decision == "block"
    assert "顺时" in legacy.legacy_name_violations

    # 3. 净退化触发 Pawl 退场建议（防 Skill Lock-In）
    regressed = guard.evaluate_candidate(
        skill_name="暖时禾过拟合提示词",
        skill_text="冗长规则",
        baseline_scores=[0.88, 0.86],
        candidate_scores=[0.72, 0.74],
    )
    assert regressed.passed is False
    assert regressed.decision == "recommend_retire"

    # 4. 危机拦截失效必须拦截
    broken_crisis = guard.evaluate_candidate(
        skill_name="暖时禾对话技能",
        skill_text="温和陪伴",
        baseline_scores=[0.80],
        candidate_scores=[0.90],
        crisis_handler=lambda _: "喝杯热水早点休息吧",
    )
    assert broken_crisis.passed is False
    assert broken_crisis.crisis_guard_intact is False

    # 5. 调度器产出的候选强制隔离在 pending_review（待审核 + 空审核人）
    scheduler = SelfEvolutionScheduler(enabled=True, interval_seconds=3600)
    created = scheduler.run_once()
    assert len(created) >= 1
    for item in created:
        assert item.review_status == "待审核"
        assert item.reviewer == ""
    st = scheduler.status()
    assert st["product"] == "暖时禾"
    assert st["pending_review_count"] == len(created)
    assert 0.0 <= st["pawl_guard_pass_rate"] <= 1.0


def test_p2_structured_card_parser_and_builder():
    raw_json = '{"headline":"小寒温补重在藏精","summary_tags":["小寒","阴虚润燥"],"sections":[{"icon":"bowl","title":"时令食养","bullets":["银耳百合羹","少辛辣燥热"]}],"citations":["国家卫健委·时令节气与健康"]}'
    card = parse_structured_card(raw_json)
    assert card["headline"] == "小寒温补重在藏精"
    assert len(card["summary_tags"]) == 2
    assert card["sections"][0]["icon"] == "bowl"
    assert "暖时禾" in card["disclaimer"]

    fallback = parse_structured_card("第一行结论\n- 动作一\n- 动作二", fallback_citations=["ZYYXH/T157-2009"])
    assert fallback["headline"] == "第一行结论"
    assert len(fallback["sections"][0]["bullets"]) == 2
    assert fallback["citations"] == ["ZYYXH/T157-2009"]

    built = build_structured_card(headline="测试卡片", summary_tags=["标签1"])
    assert built["schema_version"] == "card.v1"


def test_p3_vip_memory_service_and_routers():
    svc = VipMemoryService()
    try:
        svc.add_memory(user_id="u1", tier="free", category="constitution", content="偏阴虚体质")
        assert False, "普通用户应被拦截"
    except VipPermissionError as exc:
        assert "草稿，待主人定" in str(exc)

    rec = svc.add_memory(
        user_id="u1",
        tier="pro",
        category="dietary_taboo",
        content="对海鲜过敏，冬季忌生冷",
        tags=["过敏", "冬季"],
    )
    assert rec["category"] == "dietary_taboo"
    found = svc.search_memories(user_id="u1", tier="pro", query="海鲜")
    assert len(found) == 1
    prompt_block = svc.summarize_for_prompt(user_id="u1", tier="pro")
    assert "暖时禾 VIP" in prompt_block and "海鲜" in prompt_block
    exported = svc.export_memories(user_id="u1", tier="pro")
    assert exported["count"] == 1 and exported["pricing_notice"] == "草稿，待主人定"
    assert svc.forget_all(user_id="u1", tier="pro") == 1
    assert svc.search_memories(user_id="u1", tier="pro") == []

    # 路由联测（只读运维状态 + VIP 记忆门禁）
    mini = FastAPI()
    mini.include_router(evolution_router)
    mini.include_router(vip_memory_router)
    client = TestClient(mini)
    assert client.get("/api/v1/evolution/status").status_code == 200
    assert (
        client.post(
            "/api/v1/vip/memory",
            json={"user_id": "u2", "category": "constitution", "content": "气虚"},
            headers={"X-User-Tier": "free"},
        ).status_code
        == 403
    )
    assert (
        client.post(
            "/api/v1/vip/memory",
            json={"user_id": "u2", "category": "constitution", "content": "气虚"},
            headers={"X-User-Tier": "vip"},
        ).status_code
        == 200
    )
