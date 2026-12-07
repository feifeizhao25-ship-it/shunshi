"""图片、视频、语音三个出口都要带 AI 标识。不调用外部生成服务。"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "app/router"


def test_image_and_video_responses_include_the_disclosure():
    for name in ("multimodal_images.py", "multimodal_videos.py"):
        text = (ROOT / name).read_text(encoding="utf-8")
        assert "ai_disclosure" in text
        assert "ensure_prompt_allowed" in text


def test_speech_response_keeps_the_implicit_ai_header():
    text = (ROOT / "multimodal_speech.py").read_text(encoding="utf-8")
    assert "AI_HEADERS" in text
    assert "ensure_prompt_allowed" in text
    headers = (ROOT.parents[0] / "aigc.py").read_text(encoding="utf-8")
    assert 'X-AI-Generated' in headers
