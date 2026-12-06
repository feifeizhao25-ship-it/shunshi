"""B2-R1013-1：公开文案里不能把中成药名和「推荐 / 主治」写在一起。"""
from pathlib import Path

from app.safety.public_medicine_scan import recommendation_hits

ROOT = Path(__file__).resolve().parents[2]
SCAN_ROOTS = (
    ROOT / "android-cn" / "lib",
    ROOT / "ios-cn" / "lib",
    ROOT / "backend" / "app" / "library",
)
SKIP_NAMES = {"tcm_medication.py", "public_medicine_scan.py"}


def test_recommending_a_patent_medicine_is_a_hit():
    assert recommendation_hits("晚上推荐服用六味地黄丸") == ["六味地黄丸"]
    assert recommendation_hits("枸杞的主治是补肾") == []


def test_a_warning_without_a_named_medicine_is_not_a_hit():
    assert recommendation_hits("不要自行服用中成药，用药请遵医嘱") == []


def test_public_copy_has_no_patent_medicine_recommendation():
    hits: list[str] = []
    for folder in SCAN_ROOTS:
        if not folder.exists():
            continue
        for path in folder.rglob("*"):
            if path.suffix not in {".dart", ".py", ".json", ".md"}:
                continue
            if path.name in SKIP_NAMES:
                continue
            found = recommendation_hits(path.read_text(encoding="utf-8", errors="ignore"))
            hits.extend(f"{path.relative_to(ROOT)}:{name}" for name in found)
    assert hits == []
