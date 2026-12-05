// 诊断报告 P2-05b：「我的」页登录后档位恒显示「—」。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/data/storage/storage_manager.dart';
import 'package:shunshi/presentation/pages/profile/profile_page_v2.dart';

Future<void> _open(WidgetTester tester, Future<bool?> Function() read) async {
  SharedPreferences.setMockInitialValues({'auth_token': 'local-test'});
  await StorageManager.init();
  await tester.pumpWidget(MaterialApp(home: ProfilePageV2(readMembership: read)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signed-in free account shows 免费版, not —', (tester) async {
    await _open(tester, () async => false);
    expect(find.text('免费版'), findsWidgets);
  });

  testWidgets('signed-in member shows 会员', (tester) async {
    await _open(tester, () async => true);
    expect(find.text('会员'), findsWidgets);
  });

  testWidgets('status that cannot be read shows 状态待查询', (tester) async {
    await _open(tester, () async => throw Exception('offline'));
    expect(find.text('状态待查询'), findsWidgets);
  });
}
