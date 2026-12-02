import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/login/login_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('发行清单禁止明文 http，调试清单才允许本机', () {
    final release = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(release, contains('android:usesCleartextTraffic="false"'));
    expect(Directory('android/app/src/release').existsSync(), isFalse);

    final debugManifest = File('android/app/src/debug/AndroidManifest.xml').readAsStringSync();
    expect(debugManifest, contains('network_security_config'));
    expect(debugManifest, isNot(contains('usesCleartextTraffic="true"')));

    final debugConfig = File('android/app/src/debug/res/xml/network_security_config.xml').readAsStringSync();
    expect(debugConfig, contains('cleartextTrafficPermitted="false"'));
    expect(debugConfig, contains('10.0.2.2'));
    expect(debugConfig, contains('localhost'));
  });

  testWidgets('安卓登录页不显示 Apple，登录和获取验证码有无障碍名', (tester) async {
    final semantics = tester.ensureSemantics();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await tester.binding.setSurfaceSize(const Size(900, 2200));
    try {
      await tester.pumpWidget(const MaterialApp(home: LoginPage()));
      await tester.pump();

      expect(find.text('Apple'), findsNothing);
      expect(find.text('微信'), findsOneWidget);
      expect(find.bySemanticsLabel('登录'), findsOneWidget);
      expect(find.bySemanticsLabel('获取验证码'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDefaultTargetPlatformOverride = null;
      await tester.binding.setSurfaceSize(null);
      semantics.dispose();
    }
  });

  testWidgets('iOS 登录页保留 Apple 入口', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.binding.setSurfaceSize(const Size(900, 2200));
    try {
      await tester.pumpWidget(const MaterialApp(home: LoginPage()));
      await tester.pump();

      expect(find.text('Apple'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDefaultTargetPlatformOverride = null;
      await tester.binding.setSurfaceSize(null);
    }
  });
}
