"""
知识库加载与分块模块
按 Markdown 标题层级自动分块，保留元数据
支持主库 + 补充篇
"""
from __future__ import annotations
import re
import os
import logging
import json
from datetime import date
from pathlib import Path
from typing import Optional
from dataclasses import dataclass, field

logger = logging.getLogger(__name__)

# 运行时直接读取仓库内受版本控制的权威文稿目录。
#
# 这个目录在仓库根上，而后端镜像的构建上下文是 backend/（Dockerfile 只 COPY app），
# 镜像里根本没有它：启动时 load_knowledge_bases() 抛 FileNotFoundError，
# **整个后端起不来**。部署时由 compose 把目录只读挂进容器，并用
# SHUNSHI_KNOWLEDGE_DIR 指过去；本地开发不设变量，仍读仓库根上的目录。
_ROOT = Path(__file__).resolve().parents[3]
_DATA_DIR = Path(os.environ.get("SHUNSHI_KNOWLEDGE_DIR") or (_ROOT / "参考文档，知识库"))
_CN_PATH = _DATA_DIR / "顺时知识库_中文版.md"
_GL_PATH = _DATA_DIR / "SEASONS_Knowledge_Base_English.md"
_CN_SUPP_PATH = _DATA_DIR / "顺时知识库_补充篇_中文版.md"
_GL_SUPP_PATH = _DATA_DIR / "SEASONS_Knowledge_Base_Supplement_English.md"
_CN_PENDING_PATH = Path(__file__).with_name("pending_cn.md")
_GL_PENDING_PATH = Path(__file__).with_name("pending_global.md")
_CN_VERIFIED_PATH = Path(__file__).with_name("verified_cn.md")
_GL_VERIFIED_PATH = Path(__file__).with_name("verified_global.md")
_SOURCE_MANIFEST_PATH = Path(__file__).with_name("source_manifest.json")
# 自改进批准入库目录。生产里 backend 与 self-improve 两个容器共用 /app/data 卷，所以可用环境变量指过去。
_APPROVED_DIR = Path(os.environ.get("SHUNSHI_APPROVED_KB_DIR") or Path(__file__).with_name("approved"))


# 4 份 legacy 文档（从未经过专业核验，2026-11-30 到期）已从 source_manifest.json 撤下，
# 用户侧运行时不再载入（改由 pending_cn.md / pending_global.md 的官方来源摘录，标「待审核」）。
# 它们只作为评测语料保留：自改进评测（金标准召回 / 忠实度基线）与测试需要同一份语料才能对比，
# 仅当 include_legacy=True（或环境变量 SHUNSHI_KB_LEGACY_EVAL=1）时载入，永远不会因此变成「已核验」。
_LEGACY_EVAL_SOURCES = {
    name: {"locale": loc, "region": region, "evidence_status": "legacy_unverified", "review_status": "待审核",
           "legacy_eval_only": True, "high_risk_allowed": False, "reviewed_at": "2026-08-30", "valid_until": "2026-11-30"}
    for name, loc, region in (
        ("顺时知识库_中文版.md", "zh-CN", "CN"), ("顺时知识库_补充篇_中文版.md", "zh-CN", "CN"),
        ("SEASONS_Knowledge_Base_English.md", "en", "GLOBAL"), ("SEASONS_Knowledge_Base_Supplement_English.md", "en", "GLOBAL"),
    )
}


# #97 从主库删掉「儿童青少年体重管理」（NHC 肥胖食养指南，见 source_manifest
# excluded_from_main_rag 的 NHC-child-obesity-diet-2024）。顺序编号因此前移，
# 后面的已核验节被指到别的 chunk_id。评测仍用原来的编号，所以这里按标题钉住，
# cn_0003 空着，不把那份指南写回 verified_cn.md。
_VERIFIED_CN_CHUNK_IDS = {
    "平衡膳食八项基本原则": "cn_0001",
    "减油、增豆、加奶": "cn_0002",
    "每天喝多少水": "cn_0004",
    "成年人每周动多少": "cn_0005",
    "成年人睡多久": "cn_0006",
}


def _apply_stable_chunk_ids(filename: str, chunks: list) -> None:
    if filename != "verified_cn.md":
        return
    for chunk in chunks:
        title = chunk.heading_path[-1] if chunk.heading_path else ""
        for needle, cid in _VERIFIED_CN_CHUNK_IDS.items():
            if needle in title:
                chunk.chunk_id = cid
                break


def _source_metadata(path: str | Path) -> dict:
    manifest = json.loads(_SOURCE_MANIFEST_PATH.read_text(encoding="utf-8"))
    filename = Path(path).name
    entry = manifest.get("documents", {}).get(filename) or _LEGACY_EVAL_SOURCES.get(filename)
    if not entry:
        raise RuntimeError(f"RAG 来源清单缺少文档: {filename}")
    meta = {"source_file": filename, **entry}
    manifest = json.loads(_SOURCE_MANIFEST_PATH.read_text(encoding="utf-8"))
    if manifest.get("knowledge_version"):
        meta["knowledge_version"] = manifest["knowledge_version"]
    # 过期来源不删除，但打上 stale 标记：检索降权，且不得作为事实陈述（见 retriever）。
    try:
        meta["stale"] = date.fromisoformat(entry["valid_until"]) < date.today()
    except (KeyError, ValueError):
        meta["stale"] = True
    return meta


_SECTION_REVIEWED = re.compile(r"暖时禾复核日期：(\d{4}-\d{2}-\d{2})")


def _apply_section_policies(filename: str, chunk: KnowledgeChunk) -> None:
    """按清单把膳食指南等条目改成一般原则，并写上复核截止日。"""
    manifest = json.loads(_SOURCE_MANIFEST_PATH.read_text(encoding="utf-8"))
    text = "\n".join(chunk.heading_path) + "\n" + chunk.content
    for policy in manifest.get("section_policies", {}).get(filename, []):
        needle = policy.get("content_contains")
        if needle and needle not in text:
            continue
        for key in ("valid_until", "principle_only", "medical_efficacy", "review_by", "review_reason"):
            if key in policy:
                chunk.metadata[key] = policy[key]
        until = chunk.metadata.get("valid_until")
        try:
            chunk.metadata["stale"] = date.fromisoformat(until) < date.today()
        except (TypeError, ValueError):
            chunk.metadata["stale"] = True
    # 来源卡的「复核日期」用这一节正文自己写的「暖时禾复核日期」，不用整份文件的日期
    # （verified_cn.md 各节复核时间不同，比如饮水一节是 2026-11-01，文件级是 2026-08-30）。
    reviewed = _SECTION_REVIEWED.search(chunk.content)
    if reviewed:
        chunk.metadata["reviewed_at"] = reviewed.group(1)


# 中文知识库标题 → 分类/季节/节气的映射
_CN_SEASON_MAP = {
    "第一章": "节气", "春季节气": "春", "夏季节气": "夏",
    "秋季节气": "秋", "冬季节气": "冬",
}
_CN_CATEGORY_MAP = {
    "第一章": "节气", "第二章": "体质", "第三章": "食疗",
    "第四章": "茶饮", "第五章": "运动", "第六章": "穴位",
    "第七章": "情绪", "第八章": "女性", "第九章": "男性",
    "第十章": "老年", "第十一章": "饮水", "第十二章": "日记",
    "第十三章": "误区", "第十四章": "对话", "第十五章": "文化",
}

# 补充篇标题 → 年龄段映射
_SUPP_AGE_GROUP_MAP = {
    "儿童养生": "children",
    "学龄前": "children",
    "学龄儿童": "children",
    "青少年": "teenager",
    "大学生": "young_adult",
    "年轻人": "young_adult",
    "职场": "professional",
    "白领": "professional",
    "备孕": "professional",
    "孕期": "professional",
    "产后": "professional",
    "中年人": "middle_age",
    "更年期": "middle_age",
    "围绝经期": "middle_age",
    "退休": "senior",
    "活力老人": "senior",
    "高龄老人": "elderly",
}

# 补充篇标题 → 场景映射
_SUPP_SCENARIO_MAP = {
    "出差": "business_trip",
    "商旅": "business_trip",
    "夜班": "night_shift",
    "倒班": "night_shift",
    "健身": "fitness",
    "运动达人": "fitness",
    "电子设备": "desk_work",
    "久坐": "desk_work",
    "情绪困扰": "stress",
    "焦虑": "stress",
    "抑郁": "stress",
    "素食": "vegetarian",
    "减重": "weight_loss",
    "控重": "weight_loss",
    "备考": "exam_prep",
    "考试": "exam_prep",
    "新手父母": "parent",
    "育儿": "parent",
}

# 英文知识库标题 → 分类映射
_GL_CATEGORY_MAP = {
    "Chapter 1": "Seasonal Living", "Chapter 2": "Sleep",
    "Chapter 3": "Emotional Wellness", "Chapter 4": "Breathing & Meditation",
    "Chapter 5": "Movement", "Chapter 6": "Tea",
    "Chapter 7": "Nutrition", "Chapter 8": "Journaling",
    "Chapter 9": "AI Companion", "Chapter 10": "Wellness Rituals",
    "Chapter 11": "Family Wellness",
}

# 英文补充篇 → 年龄段映射
_GL_SUPP_AGE_GROUP_MAP = {
    "Children": "children",
    "Teenagers": "teenager",
    "Young Adults": "young_adult",
    "Professionals": "professional",
    "Middle-Aged": "middle_age",
    "Seniors": "senior",
    "Elderly": "elderly",
}


@dataclass
class KnowledgeChunk:
    """知识库分块"""
    chunk_id: str
    content: str
    heading_path: list  # e.g. ["第一章：二十四节气养生", "一、春季节气", "1. 立春"]
    metadata: dict = field(default_factory=dict)

    @property
    def path_str(self) -> str:
        return " / ".join(self.heading_path)


def _parse_markdown_into_chunks(
    text: str,
    lang: str,
    target_chunk_size: int = 600,
    overlap_ratio: float = 0.3,
    source: str = "main",
) -> list[KnowledgeChunk]:
    """
    将 Markdown 文本按标题层级切分成 chunks。

    策略:
    1. 先按 #### (level 4) 切分，每个 section 作为一个候选块
    2. 如果某 section 太长，按段落再切分并保留重叠
    3. 每个 chunk 保留完整的标题路径和 metadata
    """
    lines = text.split("\n")
    chunks: list[KnowledgeChunk] = []
    chunk_counter = 0

    # 用正则识别标题行及其层级
    heading_re = re.compile(r"^(#{2,4})\s+(.+)$")

    current_h2 = ""
    current_h3 = ""
    current_h4 = ""
    current_section_lines: list[str] = []
    current_metadata: dict = {"source": source}

    def _flush_section():
        nonlocal chunk_counter
        content = "\n".join(current_section_lines).strip()
        if not content or len(content) < 30:
            return

        heading_path = []
        if current_h2:
            heading_path.append(current_h2)
        if current_h3:
            heading_path.append(current_h3)
        if current_h4:
            heading_path.append(current_h4)

        # 如果块太长，按段落二次切分
        if len(content) > target_chunk_size * 1.8:
            _split_long_content(
                content, heading_path, current_metadata, lang,
                target_chunk_size, overlap_ratio, chunks
            )
        else:
            chunk_counter += 1
            chunks.append(KnowledgeChunk(
                chunk_id=f"{lang}_{chunk_counter:04d}",
                content=content,
                heading_path=heading_path,
                metadata=dict(current_metadata),
            ))

    for line in lines:
        m = heading_re.match(line)
        if m:
            # 遇到新标题 → flush 当前 section
            _flush_section()
            current_section_lines = [line]
            level = len(m.group(1))
            title = m.group(2).strip()

            if level == 2:
                current_h2 = title
                current_h3 = ""
                current_h4 = ""
                current_metadata = _extract_metadata(title, lang, source=source)
            elif level == 3:
                current_h3 = title
                current_h4 = ""
                # 补充 metadata
                extra = _extract_metadata(title, lang, parent=current_h2, source=source)
                current_metadata.update(extra)
            elif level == 4:
                current_h4 = title
                extra = _extract_metadata(title, lang, parent_h3=current_h3, source=source)
                current_metadata.update(extra)
        else:
            current_section_lines.append(line)

    # flush 最后一个 section
    _flush_section()

    logger.info(f"[KB] 解析完成: lang={lang}, source={source}, chunks={len(chunks)}")
    return chunks


def _split_long_content(
    content: str,
    heading_path: list,
    metadata: dict,
    lang: str,
    target_size: int,
    overlap_ratio: float,
    chunks: list,
):
    """将过长的内容按段落切分，保留重叠"""
    paragraphs = re.split(r"\n{2,}", content)
    buffer_lines: list[str] = []
    buffer_len = 0
    overlap_size = int(target_size * overlap_ratio)
    chunk_counter = sum(1 for c in chunks if c.chunk_id.startswith(f"{lang}_"))
    sub_counter = 0

    def _flush_buffer():
        nonlocal chunk_counter, sub_counter
        text = "\n\n".join(buffer_lines).strip()
        if not text or len(text) < 30:
            return
        sub_counter += 1
        chunk_counter += 1
        chunks.append(KnowledgeChunk(
            chunk_id=f"{lang}_{chunk_counter:04d}_{sub_counter}",
            content=text,
            heading_path=list(heading_path),
            metadata=dict(metadata),
        ))

    for para in paragraphs:
        para = para.strip()
        if not para:
            continue

        buffer_lines.append(para)
        buffer_len += len(para)

        if buffer_len >= target_size:
            _flush_buffer()
            # 保留重叠：保留末尾几段
            overlap_lines: list[str] = []
            overlap_len = 0
            for bl in reversed(buffer_lines):
                if overlap_len + len(bl) > overlap_size:
                    break
                overlap_lines.insert(0, bl)
                overlap_len += len(bl)
            buffer_lines = overlap_lines
            buffer_len = overlap_len

    # flush 剩余
    if buffer_lines:
        _flush_buffer()


def _extract_metadata(title: str, lang: str, parent: str = "", parent_h3: str = "", source: str = "main") -> dict:
    """从标题提取 metadata"""
    meta: dict = {"source": source}

    if lang == "cn":
        # 提取分类
        for key, cat in _CN_CATEGORY_MAP.items():
            if key in title:
                meta["category"] = cat
                break
        # 提取季节
        for key, season in _CN_SEASON_MAP.items():
            if key in title:
                meta["season"] = season
                break
        if "春" in title and "季节" in title:
            meta["season"] = "春"
        elif "夏" in title and "季节" in title:
            meta["season"] = "夏"
        elif "秋" in title and "季节" in title:
            meta["season"] = "秋"
        elif "冬" in title and "季节" in title:
            meta["season"] = "冬"

        # 从 #### 标题提取节气
        if parent_h3 and "节气" in parent_h3:
            solar_terms = [
                "立春", "雨水", "惊蛰", "清明", "谷雨",
                "立夏", "小满", "芒种", "夏至", "小暑", "大暑",
                "立秋", "处暑", "白露", "秋分", "寒露", "霜降",
                "立冬", "小雪", "大雪", "冬至", "小寒", "大寒",
            ]
            for st in solar_terms:
                if st in title:
                    meta["solar_term"] = st
                    break

        # 从 #### 标题提取体质
        constitutions = ["平和", "气虚", "阳虚", "阴虚", "痰湿", "湿热", "血瘀", "气郁", "特禀"]
        for c in constitutions:
            if c in title:
                meta["constitution"] = c
                break

        # 提取子类别
        sub_categories = ["饮食", "运动", "茶饮", "穴位", "情绪", "食疗", "运动操", "误区", "名言"]
        for sc in sub_categories:
            if sc in title:
                meta["sub_category"] = sc
                break

        # 补充篇额外 metadata: age_group, scenario
        if source == "supplement":
            # 合并 parent + title + parent_h3 进行匹配
            combined = f"{parent} {title} {parent_h3}"
            for key, age_group in _SUPP_AGE_GROUP_MAP.items():
                if key in combined:
                    meta["age_group"] = age_group
                    break
            for key, scenario in _SUPP_SCENARIO_MAP.items():
                if key in combined:
                    meta["scenario"] = scenario
                    break

    else:
        # 英文
        for key, cat in _GL_CATEGORY_MAP.items():
            if key in title:
                meta["category"] = cat
                break
        # 提取季节
        seasons_map = {
            "Spring": "spring", "Summer": "summer",
            "Autumn": "autumn", "Winter": "winter",
        }
        for key, val in seasons_map.items():
            if key in title:
                meta["season"] = val
                break

        # 补充篇额外 metadata: age_group
        if source == "supplement":
            combined = f"{parent} {title} {parent_h3}"
            for key, age_group in _GL_SUPP_AGE_GROUP_MAP.items():
                if key in combined:
                    meta["age_group"] = age_group
                    break

    return meta


class KnowledgeBase:
    """内存中的知识库"""

    def __init__(self, lang: str):
        self.lang = lang
        self.chunks: list[KnowledgeChunk] = []
        self.loaded = False

    def load(self, path: Optional[str] = None):
        """从 markdown 文件加载"""
        if path is None:
            path = _CN_PATH if self.lang == "cn" else _GL_PATH

        if not os.path.exists(path):
            raise FileNotFoundError(
                f"知识库文件不存在: {path}（部署时请挂载知识库目录并设置 SHUNSHI_KNOWLEDGE_DIR）"
            )

        with open(path, "r", encoding="utf-8") as f:
            text = f.read()

        new_chunks = _parse_markdown_into_chunks(text, self.lang, source="main")
        source_metadata = _source_metadata(path)
        filename = Path(path).name
        _apply_stable_chunk_ids(filename, new_chunks)
        for chunk in new_chunks:
            chunk.metadata.update(source_metadata)
            _apply_section_policies(filename, chunk)
        self.chunks.extend(new_chunks)
        self.loaded = True
        logger.info(f"[KB] {self.lang} 主知识库加载完成: {len(new_chunks)} chunks")

    def load_supplement(self, path: Optional[str] = None):
        """加载补充篇知识库"""
        if path is None:
            path = _CN_SUPP_PATH if self.lang == "cn" else _GL_SUPP_PATH

        if not os.path.exists(path):
            raise FileNotFoundError(f"补充篇不存在: {path}")

        with open(path, "r", encoding="utf-8") as f:
            text = f.read()

        new_chunks = _parse_markdown_into_chunks(text, self.lang, source="supplement")
        source_metadata = _source_metadata(path)
        for chunk in new_chunks:
            chunk.metadata.update(source_metadata)
        self.chunks.extend(new_chunks)
        logger.info(f"[KB] {self.lang} 补充篇加载完成: {len(new_chunks)} chunks, 总计: {len(self.chunks)}")

    def load_approved(self, directory: Optional[Path] = None) -> int:
        """加载自改进闭环经企业微信批准入库的条目（approved/ 目录 + approved_manifest.json）。

        只加载清单里存在、字段齐全、未过期、未被取代的条目；其余一律忽略。
        没有 approved/ 目录或清单时什么都不做，因此对现有部署零影响。
        """
        directory = Path(directory) if directory else _APPROVED_DIR
        manifest_path = directory / "approved_manifest.json"
        if not manifest_path.exists():
            return 0
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        loaded = 0
        today = date.today()
        for entry_id, meta in manifest.get("entries", {}).items():
            md = directory / f"{entry_id}.md"
            required = ("reviewed_at", "valid_until", "reviewer", "url", "content_hash")
            if not md.exists() or any(not meta.get(k) for k in required) or meta.get("superseded_by"):
                continue
            if date.fromisoformat(meta["valid_until"]) < today:
                continue
            # 状态：缺省按现行；已废止/被替代的不加载；征求意见稿可被检索，但不算「已核验现行」，
            # evidence.verified_cn_context 只取 verified_official，所以不会被当成现行规则回答。
            status = meta.get("status", "in_force")
            if status in ("expired", "superseded"):
                continue
            evidence = "verified_official" if status == "in_force" else "draft_consultation"
            chunks = _parse_markdown_into_chunks(md.read_text(encoding="utf-8"), self.lang, source="approved")
            for chunk in chunks:
                chunk.metadata.update({
                    "source_file": f"approved/{entry_id}.md",
                    "evidence_status": evidence,
                    "kb_status": status,
                    "high_risk_allowed": False,
                    "locale": "zh-CN", "region": "CN",
                    "reviewed_at": meta["reviewed_at"],
                    "valid_until": meta["valid_until"],
                    "reviewer": meta["reviewer"],
                    "url": meta["url"],
                })
            self.chunks.extend(chunks)
            loaded += len(chunks)
        if loaded:
            logger.info(f"[KB] {self.lang} 自改进已批准条目加载: {loaded} chunks")
        return loaded

    def get_all_content(self) -> str:
        """获取所有内容（用于 TF-IDF 训练）"""
        return "\n\n".join([c.content for c in self.chunks])

    def get_stats(self) -> dict:
        """获取统计信息"""
        categories = set()
        seasons = set()
        age_groups = set()
        total_chars = 0
        main_count = 0
        supp_count = 0

        for chunk in self.chunks:
            if chunk.metadata.get("category"):
                categories.add(chunk.metadata["category"])
            if chunk.metadata.get("season"):
                seasons.add(chunk.metadata["season"])
            if chunk.metadata.get("age_group"):
                age_groups.add(chunk.metadata["age_group"])
            total_chars += len(chunk.content)
            if chunk.metadata.get("source") == "supplement":
                supp_count += 1
            else:
                main_count += 1

        return {
            "lang": self.lang,
            "total_chunks": len(self.chunks),
            "main_chunks": main_count,
            "supplement_chunks": supp_count,
            "total_chars": total_chars,
            "categories": sorted(categories),
            "seasons": sorted(seasons),
            "age_groups": sorted(age_groups),
            "loaded": self.loaded,
        }

    def get_categories(self) -> list[str]:
        """获取所有分类"""
        cats = set()
        for chunk in self.chunks:
            if chunk.metadata.get("category"):
                cats.add(chunk.metadata["category"])
        return sorted(cats)


# 全局知识库实例
cn_kb = KnowledgeBase("cn")
gl_kb = KnowledgeBase("gl")


_legacy_loaded = False


def load_knowledge_bases(force: bool = False, include_legacy: Optional[bool] = None):
    """启动时加载知识库。

    用户侧运行时（默认）：已核验文稿 + 官方来源摘录（待审核）+ 经批准入库的条目。
    include_legacy=True（评测 / 测试语料）：另外载入 4 份 legacy_unverified 文档。
    """
    global _legacy_loaded
    if include_legacy is None:
        include_legacy = os.environ.get("SHUNSHI_KB_LEGACY_EVAL") == "1"
    if (
        not force
        and cn_kb.loaded
        and gl_kb.loaded
        and cn_kb.chunks
        and gl_kb.chunks
        and _legacy_loaded == include_legacy
    ):
        return
    logger.info("[KB] 开始加载知识库...")
    cn_kb.chunks.clear()
    gl_kb.chunks.clear()
    cn_kb.loaded = False
    gl_kb.loaded = False
    if include_legacy:
        cn_kb.load()
        cn_kb.load_supplement()
    cn_kb.load(_CN_VERIFIED_PATH)
    cn_kb.load(_CN_PENDING_PATH)
    cn_kb.load_approved()
    if include_legacy:
        gl_kb.load()
        gl_kb.load_supplement()
    gl_kb.load(_GL_VERIFIED_PATH)
    gl_kb.load(_GL_PENDING_PATH)
    _legacy_loaded = include_legacy
    from .embedder import init_embedders

    init_embedders()
    logger.info(f"[KB] 加载完成: CN={len(cn_kb.chunks)} chunks, GL={len(gl_kb.chunks)} chunks (legacy eval corpus: {include_legacy})")
