from app.cache.market_policy import language_for_market, market_key_part


def test_language_follows_market():
    assert language_for_market("cn") == "zh"
    assert language_for_market("") == "zh"
    assert language_for_market("intl") == "en"
    assert language_for_market("global") == "en"


def test_markets_do_not_share_a_key_part():
    assert market_key_part("cn") != market_key_part("intl")
    assert market_key_part("  CN ") == "market:cn"
    assert market_key_part("") == "market:unset"
