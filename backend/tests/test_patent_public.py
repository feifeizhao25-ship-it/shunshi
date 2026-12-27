from app.patent_public import public_interaction, public_medicines


def test_public_list_does_not_recommend_by_constitution():
    medicines = [
        {"id": "a", "name": "示例丸", "category": "补阴", "general_info": "仅作文化科普。", "constitution_suitable": ["阴虚"]},
        {"id": "b", "name": "另一丸", "category": "补气", "general_info": "仅作文化科普。"},
    ]
    listed = public_medicines(medicines, "阴虚")
    assert listed["constitution_filter"] is None
    assert listed["total"] == 2
    assert all(item["recommends"] is False for item in listed["medicines"])
    assert all(item["review_status"] == "待审核" for item in listed["medicines"])
    assert all("constitution_suitable" not in item for item in listed["medicines"])
    assert "主治" not in listed["note"]


def test_interaction_has_no_yes_or_no_conclusion():
    result = public_interaction("示例丸", "另一丸")
    assert result["has_interaction"] is None
    assert "不提供配伍结论" in result["warning"]
    assert result["review_status"] == "待审核"
