import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/core/config/release_surface.dart';
import 'package:shunshi/data/network/session.dart';

void main() {
  test('访客不能提问，正式账号可以，旧令牌不锁死', () {
    expect(canAskAsMember('guest', hasToken: true), isFalse);
    expect(canAskAsMember('member', hasToken: true), isTrue);
    expect(canAskAsMember(null, hasToken: true), isTrue);
    expect(canAskAsMember(null, hasToken: false), isFalse);
    expect(guestAskHint, '登录后可以问');
  });

  test('生产构建默认不显示开发入口，也不打开国际模型和额外语音', () {
    expect(ReleaseSurface.showDevSurfaces, isFalse);
    expect(ReleaseSurface.intlModelEnabled, isFalse);
    expect(ReleaseSurface.extraVoiceEnabled, isFalse);
    expect(ReleaseSurface.voiceProvider, isEmpty);
    expect(ReleaseSurface.intlModelProvider, isEmpty);
  });
}
