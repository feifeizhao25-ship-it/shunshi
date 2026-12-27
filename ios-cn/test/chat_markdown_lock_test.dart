// B2-D4-SS-9-1：对话气泡在有 Markdown 标记时走 flutter_markdown_plus。
// 仓库没有视频素材，不引入 video_player，避免空播放器。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chat replies use flutter_markdown_plus and do not ship video_player', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final chat = File('lib/presentation/pages/chat/chat_widgets.dart').readAsStringSync();
    expect(pubspec, contains('flutter_markdown_plus:'));
    expect(pubspec, isNot(contains('video_player')));
    expect(chat, contains('package:flutter_markdown_plus/flutter_markdown_plus.dart'));
    expect(chat, contains('MarkdownBody'));
    expect(chat, contains('aiReplyBody'));
    expect(chat, contains('Text.rich(boldSpans'));
  });
}
