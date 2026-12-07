from app.error_catalog import CATALOG
from app.services.model_language import EN_FALLBACK, ZH_FALLBACK, fit_model_text


def test_domestic_english_and_international_chinese_are_replaced():
    assert fit_model_text("Drink warm water.", chinese=True) == ZH_FALLBACK
    assert fit_model_text("喝点温水。", chinese=True) == "喝点温水。"
    assert fit_model_text("喝点温水。", chinese=False) == EN_FALLBACK
    assert fit_model_text("Drink warm water.", chinese=False) == "Drink warm water."
    assert fit_model_text("  ", chinese=True) == ""


def test_chinese_error_catalog_stays_chinese():
    for code, entry in CATALOG.items():
        assert any("\u4e00" <= ch <= "\u9fff" for ch in entry.zh), code
