"""B2-D4-SS-9-1: domestic chat uses flutter_markdown_plus. No video_player without a video."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_domestic_chat_markdown_and_no_video_player():
    for app in ("android-cn", "ios-cn"):
        pubspec = (ROOT / app / "pubspec.yaml").read_text(encoding="utf-8")
        chat = (ROOT / app / "lib/presentation/pages/chat/chat_widgets.dart").read_text(encoding="utf-8")
        assert "flutter_markdown_plus:" in pubspec
        assert "video_player" not in pubspec
        assert "package:flutter_markdown_plus/flutter_markdown_plus.dart" in chat
        assert "MarkdownBody" in chat
        assert "aiReplyBody" in chat
        assert "Text.rich(boldSpans" in chat
