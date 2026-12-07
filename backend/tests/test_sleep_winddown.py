import asyncio
from pathlib import Path

from app.skills.core_skills import CoreSkillExecutor, CoreSkillInput
from app.skills.sleep_audio import SLEEP_AUDIO_ASSET


def test_sleep_winddown_uses_the_bundled_audio_and_skips_the_model():
    asset = Path(__file__).resolve().parents[2] / SLEEP_AUDIO_ASSET
    assert asset.is_file()
    result = asyncio.run(CoreSkillExecutor()._execute_sleep_winddown(CoreSkillInput(user_id="u1")))
    assert result.model_used == "local"
    assert result.tokens_used == 0
    assert "呼吸音频" in result.cards[0].content
    assert "不是疾病诊断" in result.cards[0].contraindications[0]
    assert "研究" not in result.text
