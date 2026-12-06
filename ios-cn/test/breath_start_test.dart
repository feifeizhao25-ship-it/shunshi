import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/audio/audio_player_page.dart';

void main() {
  test('内置呼吸音频第一次开始要 play，之后可以 resume', () {
    expect(breathNeedsPlay(bundled: true, started: false), isTrue);
    expect(breathNeedsPlay(bundled: true, started: true), isFalse);
    expect(breathNeedsPlay(bundled: false, started: false), isFalse);
  });
}
