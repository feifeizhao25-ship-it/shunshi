import asyncio

from app.skills.core_skills import CoreSkillExecutor, CoreSkillInput
from app.skills.family_digest import digest_text


def test_digest_lists_names_and_does_not_invent_a_health_conclusion():
    text = digest_text([
        {"name": "小李", "relation": "伴侣"},
        {"name": "", "relation": ""},
    ])
    assert "记下了 2 位家人" in text
    assert "小李（伴侣）" in text
    assert "未留名" in text
    assert "不是健康结论" in text
    assert "异常" not in text
    assert digest_text([]) == "还没有记下家人。\n这只是名单，不是健康结论。"


def test_family_skill_uses_the_roster():
    executor = CoreSkillExecutor()
    result = asyncio.run(executor._execute_family_care(CoreSkillInput(
        user_id="u1",
        task_params={"family_members": [{"name": "小李", "relation": "伴侣"}]},
    )))
    assert result.model_used == "local"
    assert result.tokens_used == 0
    assert "小李（伴侣）" in result.text
    assert result.cards[0].title == "家人名单"
