from app.food_homology import herb_for_audience, public_catalog, public_conflict, skill_source
from app.safety.contraindications import filter_text, flags_from_profile


def test_breastfeeding_text_hides_maidong_and_dihuang():
    flags = flags_from_profile(life_stage="哺乳")
    assert "麦冬" not in filter_text("麦冬茶、枸杞、熟地黄", flags)
    assert "地黄" not in filter_text("麦冬茶、枸杞、熟地黄", flags)
    assert "枸杞" in filter_text("麦冬茶、枸杞、熟地黄", flags)
    assert "麦冬" in filter_text("麦冬茶", flags_from_profile(life_stage="日常"))


def test_catalog_and_skill_sources_stay_pending_and_have_no_indication():
    catalog = public_catalog()
    assert [item["name"] for item in catalog] == ["枸杞", "山药", "薏米"]
    for item in catalog:
        assert item["review_status"] == "待审核"
        assert "主治" not in item["note"]
        assert "已核验" not in item["note"]
    for skill_id in ("constitution_medicine_food", "detect_food_conflict"):
        record = skill_source(skill_id)
        assert record["review_status"] == "待审核"
        assert record["source"] and record["method"] and record["version"]


def test_breastfeeding_herb_card_drops_dihuang_from_pairs():
    shown = herb_for_audience(
        {"name_cn": "枸杞", "common_pairs": ["菊花", "熟地黄"]},
        breastfeeding=True,
    )
    assert shown is not None
    assert shown["common_pairs"] == ["菊花"]
    assert herb_for_audience({"name_cn": "麦冬", "common_pairs": []}, breastfeeding=True) is None


def test_conflict_card_does_not_state_a_poisoning_conclusion():
    shown = public_conflict({
        "combination": "菠菜 + 豆腐",
        "reason": "易致结石",
        "tcm_view": "两凉相遇相克",
        "severity": "warning",
        "recommended_interval_hours": 2,
    })
    assert shown["recommended_interval_hours"] is None
    assert "结石" not in shown["reason"]
    assert "相克" not in shown["tcm_view"]
    assert shown["review_status"] == "待审核"
