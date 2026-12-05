"""诊断报告 P1-03 / P1-09：来源卡的「已核验」徽标只能由具名审核记录驱动。"""
from datetime import date

from app.rag import evidence


class _Chunk:
    chunk_id = "c1"
    heading_path = ["睡眠"]
    content = "链接：https://example.org/x"

    def __init__(self, reviewer=None):
        self.metadata = {"source_file": "verified_cn.md", "evidence_status": "verified_official",
                         "reviewed_at": "2026-08-30", "valid_until": "2027-02-28"}
        if reviewer is not None:
            self.metadata["reviewer"] = reviewer


T = date(2026, 12, 5)


def _detail(reviewer=None):
    return evidence._details([(_Chunk(reviewer), 0.5)], "x", T)[0]


def test_no_reviewer_never_says_verified():
    d = _detail()
    assert d["reviewer_named"] is False
    cn, en = evidence._label_cn(d), evidence._label_en(d)
    assert "已核验" not in cn and "待审核" in cn
    assert "verified" not in en.lower() and "Pending review" in en


def test_blank_reviewer_is_not_a_review_record():
    d = _detail("  ")
    assert d["reviewer_named"] is False
    assert "已核验" not in evidence._label_cn(d)


def test_named_review_record_keeps_verified_label():
    d = _detail("approved-manifest-reviewer")
    assert d["reviewer_named"] is True
    assert "官方资料已核验" in evidence._label_cn(d)
    assert "Official source, verified" in evidence._label_en(d)


def test_real_cn_context_has_no_verified_badge_without_reviewer():
    _, labels, details = evidence.verified_cn_context("怎样做到食物多样、少盐少油的平衡膳食？", today=T)
    assert labels, "应至少命中一条膳食来源"
    for label, d in zip(labels, details):
        if not d["reviewer_named"]:
            assert "已核验" not in label and "待审核" in label
