"""
顺时 Skills API 路由
提供 Skill 的查询、执行、分类、统计等接口

端点:
- GET  /api/v1/skills              - Skill 列表
- GET  /api/v1/skills/practices    - 面向用户的日常练习（随请求语言返回；英文请求得到英文）
- GET  /api/v1/skills/{skill_id}   - Skill 详情
- POST /api/v1/skills/execute       - 执行 Skill
- GET  /api/v1/skills/categories    - 分类树
- GET  /api/v1/skills/stats         - 使用统计
- POST /api/v1/skills/daily-plan    - 今日养生计划

作者: Claw 🦅
日期: 2026-03-17
"""

from typing import Optional, Dict, Any, List, Union
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field, field_validator

from ..skills.skill_registry import skill_registry
from ..skills.skill_release import public_record, visible_for_market
from ..skills.orchestrator import SkillOrchestrator, SkillExecutionResult

from ..skill_access import SkillAccess, get_skill_access

from ..aigc import AI_IDENTITY_NOTICE, AI_LABEL
from ..locale_context import RequestLocale, request_locale

router = APIRouter(prefix="/api/v1/skills")


# ==================== 请求/响应模型 ====================

class SkillSummary(BaseModel):
    """Skill 摘要"""
    skill_id: str
    category: str
    name: str
    description: str
    priority: str
    recommended_model: str
    is_premium: bool
    tags: List[str] = []

    @field_validator('tags', mode='before')
    @classmethod
    def validate_tags(cls, v):
        if isinstance(v, str):
            return [v]
        if v is None:
            return []
        return v


class SkillDetail(BaseModel):
    """Skill 详情"""
    skill_id: str
    category: str
    name: str
    description: str
    version: str
    priority: str
    required_context: List[str]
    tags: List[str]
    output_schema: Dict[str, Any]
    recommended_model: str
    max_tokens: int
    is_premium: bool
    cooldown_hours: int
    dependencies: List[str]


class CategoryInfo(BaseModel):
    """分类信息"""
    category: str
    skill_count: int
    p0_count: int
    premium_count: int
    sample_skills: List[str]


class ExecuteRequest(BaseModel):
    """Skill 执行请求"""
    user_id: Optional[str] = None
    message: str
    context: Optional[Dict[str, Any]] = None
    skill_ids: Optional[List[str]] = None  # 可指定特定 Skill


class ExecuteResponse(BaseModel):
    """Skill 执行响应"""
    status: str
    final_response: str
    skills_executed: List[Dict[str, Any]]
    total_tokens: int
    total_latency_ms: int
    safety_flag: str = "none"
    follow_up: Optional[Dict[str, Any]] = None
    # AI 生成内容的显式标识：作为字段默认值，新增出口不会漏。
    ai_generated: bool = True
    ai_label: str = AI_LABEL
    ai_notice: str = AI_IDENTITY_NOTICE


class DailyPlanRequest(BaseModel):
    """今日计划请求"""
    user_id: Optional[str] = None
    context: Optional[Dict[str, Any]] = None
    plan_type: str = "light"  # light / deep / emotion / sleep / constitution / season


class StatsResponse(BaseModel):
    """统计响应"""
    total_skills: int
    category_counts: Dict[str, int]
    priority_counts: Dict[str, int]
    premium_count: int
    free_count: int


# ==================== 全局 Orchestrator（懒加载） ====================

_orchestrator: Optional[SkillOrchestrator] = None


def get_orchestrator() -> SkillOrchestrator:
    """获取或创建 Orchestrator 实例"""
    global _orchestrator
    if _orchestrator is None:
        _orchestrator = SkillOrchestrator()
    return _orchestrator


# ==================== 端点 ====================

@router.get("", response_model=List[SkillSummary])
async def list_skills(
    category: Optional[str] = Query(None, description="按分类筛选"),
    tag: Optional[str] = Query(None, description="按标签筛选"),
    priority: Optional[str] = Query(None, description="按优先级筛选"),
    premium_only: bool = Query(False, description="仅会员 Skill"),
    limit: int = Query(50, ge=1, le=200, description="返回数量"),
    offset: int = Query(0, ge=0, description="偏移量"),
):
    """
    获取 Skill 列表

    支持按分类、标签、优先级筛选，支持分页。
    """
    # 筛选
    if category:
        skills = skill_registry.get_by_category(category)
    elif tag:
        skills = skill_registry.get_by_tags([tag])
    elif priority:
        skills = skill_registry.get_by_priority(priority)
    elif premium_only:
        skills = skill_registry.get_premium_skills()
    else:
        skills = skill_registry.all_skills()

    # 分页
    paginated = skills[offset:offset + limit]

    return [
        SkillSummary(
            skill_id=s.skill_id,
            category=s.category,
            name=s.name,
            description=s.description,
            priority=s.priority,
            recommended_model=s.recommended_model,
            is_premium=s.is_premium,
            tags=s.tags,
        )
        for s in paginated
    ]


# ==================== 面向用户的日常练习（国际版 Skills 页） ====================

# 国际版 Skills 页只展示这几项：每一项都对应注册表里真实存在的 skill_id，
# 名称与说明用英文写（不是把中文名直译），不暴露内部的 safety / meta 之类的技能。
# 中文请求返回注册表里的中文名称与说明。
_PRACTICES = [
    {
        "id": "sleep_optimization", "skill_id": "generate_daily_plan_sleep",
        "en_name": "Sleep wind-down plan",
        "en_description": "A gentle evening routine to help you fall asleep and wake up steadier.",
    },
    {
        "id": "focus_improvement", "skill_id": "generate_screen_time_plan",
        "en_name": "Focus and screen time",
        "en_description": "Simple limits and breaks so your attention lasts through the day.",
    },
    {
        "id": "stress_relief", "skill_id": "generate_emotion_stress_manage",
        "en_name": "Stress relief",
        "en_description": "Small, practical steps for when the day feels like too much.",
    },
    {
        "id": "nutrition_guidance", "skill_id": "generate_meal_plan_daily",
        "en_name": "Daily meal plan",
        "en_description": "Balanced meals and snacks for today, built around ordinary ingredients.",
    },
    {
        "id": "mental_reset", "skill_id": "generate_emotion_mindful_pause",
        "en_name": "Mindful pause",
        "en_description": "A two-minute pause to slow down and come back to the present.",
    },
    {
        "id": "breathing", "skill_id": "generate_emotion_breathing",
        "en_name": "Breathing exercise",
        "en_description": "Slow, guided breathing you can do at your desk or in bed.",
    },
    {
        "id": "gratitude", "skill_id": "generate_emotion_gratitude",
        "en_name": "Gratitude practice",
        "en_description": "Three quick prompts to notice what went well today.",
    },
    {
        "id": "morning_routine", "skill_id": "generate_morning_routine",
        "en_name": "Morning routine",
        "en_description": "An easy start to the day: light, water, movement and a calm first hour.",
    },
]

_ENGLISH_FALLBACK_REPLY = (
    "We couldn't produce a suggestion this time. Please try again in a moment."
)
_ENGLISH_UNAVAILABLE = "Suggestions are temporarily unavailable. Please try again shortly."
_ENGLISH_CHECK_FAILED = (
    "This answer didn't pass our safety check. Try asking in a different way, "
    "or talk to a qualified professional."
)


def _has_cjk(text: str) -> bool:
    return any("\u4e00" <= ch <= "\u9fff" for ch in text or "")


@router.get("/practices")
async def list_practices(locale: RequestLocale = Depends(request_locale)):
    """
    面向用户的日常练习列表（国际版 Skills 页使用）。

    返回 ``{"skills": [...], "count": n, "locale": "en" | "zh"}``。
    英文请求（X-App-Market: global 或非中文 Accept-Language）得到英文名称与说明，
    中文请求得到注册表里的中文名称与说明。
    """
    items = []
    market = "intl" if locale.lang == "en" else "cn"
    for p in _PRACTICES:
        skill = skill_registry.get(p["skill_id"])
        if skill is None:
            continue
        meta = skill.release_meta()
        for key in ("sources", "method", "version", "valid_until", "reviewer"):
            if p.get(key):
                meta[key] = p[key]
        if not visible_for_market(meta, market):
            continue
        english = locale.lang == "en"
        item = {
            "id": p["id"],
            "skill_id": skill.skill_id,
            "name": p["en_name"] if english else skill.name,
            "description": p["en_description"] if english else skill.description,
            "category": skill.category,
            "is_premium": skill.is_premium,
        }
        note = public_record(meta, market).get("culture_note")
        if note:
            item["culture_note"] = note
        items.append(item)
    return {"skills": items, "count": len(items), "locale": "en" if locale.lang != "zh" else "zh"}


@router.get("/categories", response_model=List[CategoryInfo])
async def list_categories():
    """
    获取分类树

    返回所有 Skill 分类及其统计信息。
    """
    categories = skill_registry.list_categories()
    return [
        CategoryInfo(
            category=cat["category"],
            skill_count=cat["skill_count"],
            p0_count=cat["p0_count"],
            premium_count=cat["premium_count"],
            sample_skills=cat["skill_ids"],
        )
        for cat in categories
    ]


@router.get("/stats", response_model=StatsResponse)
async def get_stats():
    """
    获取 Skill 使用统计

    返回总数、分类统计、优先级统计等。
    """
    all_skills = skill_registry.all_skills()
    category_counts = skill_registry.category_counts()

    priority_counts = {"P0": 0, "P1": 0, "P2": 0}
    for s in all_skills:
        if s.priority in priority_counts:
            priority_counts[s.priority] += 1

    return StatsResponse(
        total_skills=len(all_skills),
        category_counts=category_counts,
        priority_counts=priority_counts,
        premium_count=len([s for s in all_skills if s.is_premium]),
        free_count=len([s for s in all_skills if not s.is_premium]),
    )


@router.get("/search")
async def search_skills(
    q: str = Query(..., description="搜索关键词"),
    limit: int = Query(10, ge=1, le=50),
):
    """
    搜索 Skill

    按名称、描述、标签模糊搜索。
    """
    results = skill_registry.search(q)[:limit]
    return [
        SkillSummary(
            skill_id=s.skill_id,
            category=s.category,
            name=s.name,
            description=s.description,
            priority=s.priority,
            recommended_model=s.recommended_model,
            is_premium=s.is_premium,
            tags=s.tags,
        )
        for s in results
    ]


@router.get("/{skill_id}", response_model=SkillDetail)
async def get_skill(skill_id: str):
    """
    获取 Skill 详情

    根据 skill_id 获取完整的 Skill 定义。
    """
    skill = skill_registry.get(skill_id)
    if not skill:
        raise HTTPException(status_code=404, detail=f"Skill '{skill_id}' not found")
    return SkillDetail(
        skill_id=skill.skill_id,
        category=skill.category,
        name=skill.name,
        description=skill.description,
        version=skill.version,
        priority=skill.priority,
        required_context=skill.required_context,
        tags=skill.tags,
        output_schema=skill.output_schema,
        recommended_model=skill.recommended_model,
        max_tokens=skill.max_tokens,
        is_premium=skill.is_premium,
        cooldown_hours=skill.cooldown_hours,
        dependencies=skill.dependencies,
    )


@router.post("/execute", response_model=ExecuteResponse)
async def execute_skill(
    request: ExecuteRequest,
    access: SkillAccess = Depends(get_skill_access),
    locale: RequestLocale = Depends(request_locale),
):
    """
    执行 Skill

    根据用户消息和上下文，自动识别意图并执行对应 Skill。
    也可通过 skill_ids 指定特定 Skill。
    """
    access.require(request.user_id)
    if request.skill_ids is not None and (
        not request.skill_ids or len(request.skill_ids) > 10 or
        any(skill_registry.get(skill_id) is None for skill_id in request.skill_ids)
    ):
        raise HTTPException(status_code=400, detail="请选择有效的能力，每次最多 10 项")
    for skill_id in request.skill_ids or []:
        access.require(request.user_id, skill_registry.get(skill_id).is_premium)
    orchestrator = get_orchestrator()
    english = locale.lang == "en"
    message = request.message
    if english:
        # 技能提示词是中文写的，英文请求要明确要求用英文作答。
        message = f"{message}\n\nPlease answer in English."

    try:
        result: SkillExecutionResult = await orchestrator.execute(
            user_message=message,
            user_context=request.context,
            skill_ids=request.skill_ids,
            allow_premium=access.premium,
        )
        final_response = result.final_response
        if english and _has_cjk(final_response):
            final_response = (
                _ENGLISH_CHECK_FAILED if result.safety_flag not in (None, "", "none")
                else _ENGLISH_FALLBACK_REPLY
            )
        return ExecuteResponse(
            status=result.status.value,
            final_response=final_response,
            skills_executed=[
                {
                    "skill_id": sr.skill_id,
                    "skill_name": sr.skill_name,
                    "category": sr.category,
                    "status": sr.status,
                    "model": sr.model,
                    "tokens_used": sr.tokens_used,
                    "latency_ms": sr.latency_ms,
                }
                for sr in result.skills_executed
            ],
            total_tokens=result.total_tokens,
            total_latency_ms=result.total_latency_ms,
            safety_flag=result.safety_flag,
            follow_up=result.follow_up,
        )
    except Exception:
        raise HTTPException(
            status_code=503,
            detail=_ENGLISH_UNAVAILABLE if english else "建议生成服务暂时不可用，请稍后重试",
        ) from None


@router.post("/daily-plan", response_model=ExecuteResponse)
async def generate_daily_plan(request: DailyPlanRequest, access: SkillAccess = Depends(get_skill_access)):
    """
    生成今日养生计划

    plan_type:
    - light: 轻量版（3条核心建议）
    - deep: 深度版（详细全案）
    - emotion: 情绪关怀计划
    - sleep: 睡眠优化计划
    - constitution: 体质调理计划
    - season: 节气养生计划
    """
    access.require(request.user_id)
    # 映射 plan_type 到 skill_id
    plan_skill_map = {
        "light": "generate_daily_plan_light",
        "deep": "generate_daily_plan_deep",
        "emotion": "generate_daily_plan_emotion",
        "sleep": "generate_daily_plan_sleep",
        "constitution": "generate_daily_plan_constitution",
        "season": "generate_daily_plan_season",
    }

    skill_id = plan_skill_map.get(request.plan_type)
    if skill_id is None:
        raise HTTPException(status_code=400, detail="不支持的计划类型，请重新选择")
    skill = skill_registry.get(skill_id)
    if not skill:
        raise HTTPException(
            status_code=503,
            detail="所选计划暂时不可用，请稍后重试"
        )

    access.require(request.user_id, skill.is_premium)
    orchestrator = get_orchestrator()
    message = f"请为我生成{skill.name}"

    try:
        result: SkillExecutionResult = await orchestrator.execute(
            user_message=message,
            user_context=request.context or {},
            skill_ids=[skill_id],
            allow_premium=access.premium,
        )
        return ExecuteResponse(
            status=result.status.value,
            final_response=result.final_response,
            skills_executed=[
                {
                    "skill_id": sr.skill_id,
                    "skill_name": sr.skill_name,
                    "category": sr.category,
                    "status": sr.status,
                    "model": sr.model,
                    "tokens_used": sr.tokens_used,
                    "latency_ms": sr.latency_ms,
                }
                for sr in result.skills_executed
            ],
            total_tokens=result.total_tokens,
            total_latency_ms=result.total_latency_ms,
            safety_flag=result.safety_flag,
            follow_up=result.follow_up,
        )
    except Exception:
        raise HTTPException(status_code=503, detail="计划生成服务暂时不可用，请稍后重试") from None
