"""暖时禾权威知识库（主库 182 条，其中本次新增 A 级 101 条；B 级 23 条移入暂存区）与 12 个 Skills v2 规范校验测试。"""
import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
BACKEND_LIB = REPO / "backend/app/library/data/reference_entries_v1.json"
IOS_LIB = REPO / "ios-cn/assets/library/reference_entries_v1.json"
ANDROID_LIB = REPO / "android-cn/assets/library/reference_entries_v1.json"
SKILLS_V2_DIR = REPO / "backend/app/skills/packs_v2"
OLD_NAMES = ("顺时", "见己", "分发侠")


def test_nuanshihe_kb_entries_count_pending_and_clean():
    raw_text = BACKEND_LIB.read_text(encoding="utf-8")
    assert "12356" not in raw_text, "后端主库必须使用 {crisis_hotline} 占位符"
    doc = json.loads(raw_text)
    entries = doc["entries"]
    assert len(entries) == 182
    ids = [e["id"] for e in entries]
    assert len(ids) == len(set(ids)), "条目 ID 不得重复"

    # 新增与历史导入条目（原有 81 条之后）必须全部为待审核且无旧名、无虚构审稿人；B 级来源不进主库
    new_entries = entries[81:]
    assert len(new_entries) == 101
    assert all(e["source"]["tier"] == "A" for e in entries)
    for e in new_entries:
        assert e.get("review_status") == "待审核", e["id"]
        assert not e.get("reviewer"), e["id"]
        blob = json.dumps(e, ensure_ascii=False)
        for old in OLD_NAMES:
            assert old not in blob, f"{e['id']} 包含旧名 {old}"


def test_nuanshihe_kb_app_assets_synced():
    backend_resolved = json.loads(
        BACKEND_LIB.read_text(encoding="utf-8").replace("{crisis_hotline}", "12356")
    )
    assert json.loads(IOS_LIB.read_text(encoding="utf-8")) == backend_resolved
    assert json.loads(ANDROID_LIB.read_text(encoding="utf-8")) == backend_resolved


def test_nuanshihe_skills_v2_complete_and_clean():
    catalog = json.loads((SKILLS_V2_DIR / "catalog_v2.json").read_text(encoding="utf-8"))
    assert catalog["product"] == "暖时禾"
    assert catalog["review_status"] == "待审核"
    assert catalog["total_skills"] == 12
    assert len(catalog["skills"]) == 12
    for sk in catalog["skills"]:
        assert sk["id"].startswith("nsh-")
        assert sk["review_status"] == "待审核"
        md_path = SKILLS_V2_DIR / sk["path"]
        spec_path = SKILLS_V2_DIR / sk["spec_path"]
        assert md_path.exists() and spec_path.exists()
        for p in (md_path, spec_path):
            txt = p.read_text(encoding="utf-8")
            for old in OLD_NAMES:
                assert old not in txt, f"{p} 包含旧名 {old}"
