"""REQ-R5X-6: domestic chat does not read a shared SiliconFlow key name."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_chat_provider_uses_only_the_shunshi_key():
    text = (ROOT / "backend/app/llm/domestic_gateway.py").read_text(encoding="utf-8")
    assert '("SHUNSHI_SILICONFLOW_API_KEY",)' in text
    assert '("SHUNSHI_SILICONFLOW_API_KEY", "SILICONFLOW_API_KEY")' not in text
