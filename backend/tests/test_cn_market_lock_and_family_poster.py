"""国内版市场锁定与家庭关怀海报中文关系。"""
import pytest

from app.locale_context import resolve_locale
from app.services.share_poster import build_family_care_poster, family_relation_zh


def test_explicit_cn_market_locks_chinese_even_with_english_browser():
    loc = resolve_locale("en-US", "cn", None)
    assert loc.market == "cn"
    assert loc.lang == "zh"
    assert loc.is_global is False


def test_english_accept_language_without_market_still_goes_global():
    loc = resolve_locale("en-US", None, None)
    assert loc.market == "global"
    assert loc.lang == "en"


def test_family_relation_english_enums_map_to_chinese():
    assert family_relation_zh("parent") == "父母"
    assert family_relation_zh("father") == "父亲"
    assert family_relation_zh("mother") == "母亲"
    assert family_relation_zh("spouse") == "配偶"
    assert family_relation_zh("child") == "子女"
    assert family_relation_zh("elder") == "长辈"
    assert family_relation_zh("friend") == "亲友"
    assert family_relation_zh("other") == "家人"
    assert family_relation_zh("母亲") == "母亲"
    assert family_relation_zh("") == "家人"


def test_family_poster_uses_chinese_relation_and_distinct_copy():
    poster = build_family_care_poster({
        "term": "冬至",
        "relation": "parent",
        "member_name": "张三",
        "disclaimer": "以上内容仅供日常生活参考，不构成医疗诊断。",
    })
    assert poster["subtitle"] == "给父母的日常关怀"
    assert poster["summary"] != poster["subtitle"]
    assert "parent" not in poster["subtitle"]
    assert "parent" not in poster["summary"]
    assert "父母" in poster["subtitle"]
    blob = str(poster)
    assert "张三" not in blob
    assert poster["subtitle"] not in poster["summary"]


@pytest.mark.signed_in
def test_subscription_status_stays_chinese_when_cn_market_and_english_language(client):
    headers = {"Accept-Language": "en-US", "X-App-Market": "cn"}
    body = client.get("/api/v1/subscription/status", headers=headers).json()
    plan_name = body["data"]["plan_name"]
    assert plan_name == "免费版"
    assert plan_name != "Free"


@pytest.mark.signed_in
def test_subscription_status_without_cn_market_follows_english_language(client):
    headers = {"Accept-Language": "en-US"}
    body = client.get("/api/v1/subscription/status", headers=headers).json()
    assert body["data"]["plan_name"] == "Free"
