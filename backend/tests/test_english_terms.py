import re

from app.router.localization import TCM_TERMS, term_for_language

_CJK = re.compile(r"[\u4e00-\u9fff]")


def test_english_term_cards_have_no_chinese_characters():
    for term in TCM_TERMS.values():
        card = term_for_language(term, "en")
        blob = " ".join(str(value) for value in card.values())
        assert _CJK.search(blob) is None
        assert card["review_status"] == "Pending review"
        assert card["translation"]


def test_chinese_term_cards_keep_the_chinese_word():
    card = term_for_language(TCM_TERMS["qi"], "zh-CN")
    assert card["translation"] == "气"
    assert card["review_status"] == "待审核"
    assert "已核验" not in card["review_status"]
