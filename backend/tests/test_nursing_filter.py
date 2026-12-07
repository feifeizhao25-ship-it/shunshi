from app.skills.nursing_filter import NURSING_HIDDEN, hide_nursing_herbs, is_nursing


def test_catalog_contains_the_two_names_until_nursing():
    catalog = "麦冬 地黄 红枣"
    assert all(name in catalog for name in NURSING_HIDDEN)
    assert hide_nursing_herbs(catalog, nursing=False) == catalog
    hidden = hide_nursing_herbs(catalog, nursing=True)
    assert "麦冬" not in hidden and "地黄" not in hidden
    assert "红枣" in hidden


def test_nursing_flag_comes_from_the_constraint_text():
    assert is_nursing(["哺乳期"])
    assert not is_nursing(["素食"])
