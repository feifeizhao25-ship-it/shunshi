"""二十四节气出处：每个节气至少两条可核对来源，新增条目待审核。"""
import json
from pathlib import Path

RAG = Path(__file__).resolve().parents[1] / "app" / "rag"
TERMS = [
    "立春", "雨水", "惊蛰", "春分", "清明", "谷雨",
    "立夏", "小满", "芒种", "夏至", "小暑", "大暑",
    "立秋", "处暑", "白露", "秋分", "寒露", "霜降",
    "立冬", "小雪", "大雪", "冬至", "小寒", "大寒",
]


def test_each_solar_term_has_two_pending_sources():
    catalog = json.loads((RAG / "solar_term_sources.json").read_text(encoding="utf-8"))
    assert catalog["review_status"] == "待审核"
    assert catalog["reviewer"] == ""
    names = [row["name"] for row in catalog["terms"]]
    assert names == TERMS
    pending = (RAG / "pending_cn.md").read_text(encoding="utf-8")
    verified = (RAG / "verified_cn.md").read_text(encoding="utf-8")
    manifest = json.loads((RAG / "source_manifest.json").read_text(encoding="utf-8"))
    assert manifest["solar_term_sources"]["review_status"] == "待审核"
    assert "二十四节气生活出处" not in verified
    for row in catalog["terms"]:
        assert row["review_status"] == "待审核"
        urls = [src["url"] for src in row["sources"]]
        assert len(urls) >= 2
        assert len(set(urls)) >= 2
        for src in row["sources"]:
            assert src["review_status"] == "待审核"
            assert src["url"].startswith("http")
            assert src["publisher"]
            assert "待审核" in pending
        assert f"### {row['name']}" in pending
        assert row["sources"][0]["url"] in pending
        blob = row["excerpt"] + pending
        for banned in ("排毒", "治疗", "处方", "诊断"):
            if banned == "诊断":
                assert "不构成医疗诊断" in pending
            else:
                assert banned not in row["excerpt"]


def test_pending_manifest_entries_are_not_marked_reviewed():
    manifest = json.loads((RAG / "source_manifest.json").read_text(encoding="utf-8"))
    solar_refs = [item for item in manifest["authoritative_references"] if item.get("solar_term")]
    assert len(solar_refs) == 24
    for item in solar_refs:
        assert item["review_status"] == "待审核"
        assert not item.get("reviewer")
