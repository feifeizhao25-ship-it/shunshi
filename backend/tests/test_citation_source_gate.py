from datetime import date

from app.rag.evidence import _details, citation_review_status


class _Chunk:
    def __init__(self, content, review_status=""):
        self.chunk_id = "c1"
        self.heading_path = ["饮水"]
        self.content = content
        self.metadata = {
            "valid_until": "2027-01-01",
            "source_file": "verified_cn.md",
            "evidence_status": "verified_official",
            "reviewed_at": "2026-08-30",
            "review_status": review_status,
            "knowledge_version": "test",
        }


def test_a_citation_without_a_link_is_not_published():
    assert _details([(_Chunk("只有正文，没有链接"), 0.4)], "饮水", today=date(2026, 12, 7)) == []


def test_a_reviewed_label_without_a_reviewer_stays_pending():
    details = _details(
        [(_Chunk("链接：https://example.com/water", review_status="已审核"), 0.4)],
        "饮水",
        today=date(2026, 12, 7),
    )
    assert details[0]["url"] == "https://example.com/water"
    assert details[0]["review_status"] == "待审核"
    assert citation_review_status({"review_status": "verified", "reviewer": ""}) == "Pending review"
