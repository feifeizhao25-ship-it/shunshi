from app.skills.food_tea_text import without_dosage_language


def test_drops_lines_that_state_a_dose_or_prescription():
    raw = "\n".join([
        "用温水泡一杯。",
        "每日1-2次，连续饮用1-2周",
        "孕妇遵医嘱",
        "3克甘草",
        "晚饭后坐一会儿。",
    ])
    cleaned = without_dosage_language(raw)
    assert cleaned == "用温水泡一杯。\n晚饭后坐一会儿。"
