import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/account/account_surface.dart';
import 'package:shunshi/presentation/account/settings_account.dart';
import 'package:shunshi/presentation/pages/chat/chat_membership.dart';
import 'package:shunshi/presentation/pages/settings/settings_page_v2.dart';

void main() {
  test('2026-11-11 follows the solar-term table: 立冬, early winter', () {
    final line = solarTermSeasonLine(DateTime(2026, 11, 11));
    expect(line, '立冬 · 孟冬之节');
    expect(line.contains('秋'), isFalse);
  });

  test('logged out ignores a stored mock name and a paid flag', () {
    final surface = accountSurface(
      loggedIn: false,
      nickname: '云水禅心',
      membershipActive: true,
      beijingDay: DateTime(2026, 11, 11),
    );
    expect(surface.name, '未登录');
    expect(surface.membership, '未登录');
    expect(surface.seasonText, '立冬 · 孟冬之节');
  });

  test('signed-in name prefers the account record; membership matches chat labels', () {
    expect(accountNickname(userInfoJson: '{"name":"小林"}', userName: '云水禅心'), '小林');
    expect(accountNickname(userName: '小林'), '小林');
    final free = accountSurface(loggedIn: true, nickname: '小林', membershipActive: false, beijingDay: DateTime(2026, 11, 11));
    expect(free.name, '小林');
    expect(free.membership, '免费版');
    expect(free.seasonText, '立冬 · 孟冬之节');
    expect(accountSurface(loggedIn: true, nickname: '小林', membershipActive: true, beijingDay: DateTime(2026, 11, 11)).membership, '会员');
    expect(accountSurface(loggedIn: true, nickname: '小林', membershipActive: true, membershipPlanName: '家和版', beijingDay: DateTime(2026, 11, 11)).membership, '家和版');
    expect(accountSurface(loggedIn: true, nickname: '小林', membershipPending: true, beijingDay: DateTime(2026, 11, 11)).membership, '正在查询');
    expect(accountSurface(loggedIn: true, nickname: '小林', beijingDay: DateTime(2026, 11, 11)).membership, '状态待查询');
    expect(accountName(loggedIn: true), '暖时禾用户');
    expect(accountNickname(userInfoJson: '{"nickname":"游客"}', userName: '林晓雨'), '林晓雨');
    expect(profileDisplayName(userInfoJson: '{"nickname":"林晓雨"}', remoteName: '游客'), '林晓雨');
    expect(profileDisplayName(remoteName: '周秀兰', userName: '林晓雨'), '周秀兰');
    expect(profileDisplayName(remoteName: '暖时禾用户'), isNull);
  });

  test('settings loader does not invent a member when logged out', () async {
    SharedPreferences.setMockInitialValues({'user_name': '朋友'});
    final surface = await loadSettingsAccount(beijingDay: DateTime(2026, 11, 11));
    expect(surface.name, '未登录');
    expect(surface.membership, '未登录');
    expect(surface.seasonText, '立冬 · 孟冬之节');
  });

  test('signed-in settings loader uses stored nickname and membership', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'session-token',
      'is_logged_in': true,
      'user_info': '{"name":"林晓雨"}',
    });
    final surface = await loadSettingsAccount(
      readMembership: () async => const MembershipDisplay(active: false, planName: '免费版'),
      readRemoteName: () async => null,
      beijingDay: DateTime(2026, 11, 11),
    );
    expect(surface.name, '林晓雨');
    expect(surface.membership, '免费版');
  });

  test('status lookup failure falls back to the same /auth/me entitlement', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'session-token',
      'is_logged_in': true,
      'user_info': '{"name":"林晓雨"}',
    });
    final surface = await loadSettingsAccount(
      readMembership: () async => throw StateError('status down'),
      readAccountMembership: () async => parseAuthMeMembership({
        'success': true,
        'data': {'is_premium': false, 'subscription_plan': 'free', 'name': '林晓雨'},
      }),
      readRemoteName: () async => '林晓雨',
      beijingDay: DateTime(2026, 11, 11),
    );
    expect(surface.membership, '免费版');
  });

  test('paid settings line uses the server plan name', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'session-token',
      'is_logged_in': true,
      'user_info': '{"name":"林晓雨"}',
    });
    final surface = await loadSettingsAccount(
      readMembership: () async => parseMembershipDisplay({
        'success': true,
        'data': {'plan': 'jiahe', 'is_active': true, 'plan_name': '家和版'},
      }),
      readRemoteName: () async => null,
      beijingDay: DateTime(2026, 11, 11),
    );
    expect(surface.membership, '家和版');
  });

  test('login flag without a cleared token still counts as signed in', () async {
    SharedPreferences.setMockInitialValues({
      'is_logged_in': true,
      'user_name': '林晓雨',
    });
    final surface = await loadLocalSettingsAccount(beijingDay: DateTime(2026, 11, 11));
    expect(surface.name, '林晓雨');
    expect(surface.membership, '状态待查询');
    final pending = await loadLocalSettingsAccount(beijingDay: DateTime(2026, 11, 11), membershipPending: true);
    expect(pending.membership, '正在查询');
  });

  test('logout clears the signed-in settings lines', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'session-token',
      'is_logged_in': true,
      'user_name': '林晓雨',
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('is_logged_in');
    await prefs.remove('user_name');
    final surface = await loadSettingsAccount(beijingDay: DateTime(2026, 11, 11));
    expect(surface.name, '未登录');
    expect(surface.membership, '未登录');
  });

  testWidgets('settings shows the shared lines, not 朋友 or 云水禅心', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(900, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(initialLocation: '/settings', routes: [
      GoRoute(
        path: '/settings',
        builder: (context, state) => SettingsPageV2(
          loadAccount: () async => accountSurface(
            loggedIn: true,
            nickname: '小林',
            membershipActive: false,
            beijingDay: DateTime(2026, 11, 11),
          ),
        ),
      ),
      GoRoute(path: '/plan-usage', builder: (context, state) => const Scaffold(body: Text('PLAN'))),
      GoRoute(path: '/privacy', builder: (context, state) => const Scaffold(body: Text('PRIVACY'))),
      GoRoute(path: '/privacy-policy', builder: (context, state) => const Scaffold(body: Text('POLICY'))),
      GoRoute(path: '/login', builder: (context, state) => const Scaffold(body: Text('LOGIN'))),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('云水禅心'), findsNothing);
    expect(find.text('朋友'), findsNothing);
    expect(find.text('小林'), findsOneWidget);
    expect(find.text('免费版'), findsOneWidget);
    expect(find.text('立冬 · 孟冬之节'), findsOneWidget);
  });

  testWidgets('signed-in settings page shows the stored nickname instead of 未登录', (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'session-token',
      'is_logged_in': true,
      'user_info': '{"name":"林晓雨"}',
    });
    tester.view.physicalSize = const Size(900, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(initialLocation: '/settings', routes: [
      GoRoute(path: '/settings', builder: (context, state) => const SettingsPageV2()),
      GoRoute(path: '/plan-usage', builder: (context, state) => const Scaffold(body: Text('PLAN'))),
      GoRoute(path: '/privacy', builder: (context, state) => const Scaffold(body: Text('PRIVACY'))),
      GoRoute(path: '/privacy-policy', builder: (context, state) => const Scaffold(body: Text('POLICY'))),
      GoRoute(path: '/login', builder: (context, state) => const Scaffold(body: Text('LOGIN'))),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('未登录'), findsNothing);
    expect(find.text('林晓雨'), findsOneWidget);
  });

  testWidgets('signed-in settings shows 免费版 after membership returns, even if personalization is slow', (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'session-token',
      'is_logged_in': true,
      'user_info': '{"name":"林晓雨"}',
    });
    tester.view.physicalSize = const Size(900, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(initialLocation: '/settings', routes: [
      GoRoute(
        path: '/settings',
        builder: (context, state) => SettingsPageV2(
          loadAccount: () async => accountSurface(
            loggedIn: true,
            nickname: '林晓雨',
            membershipActive: false,
            beijingDay: DateTime(2026, 11, 11),
          ),
          loadPersonalization: () async {
            await Future<void>.delayed(const Duration(seconds: 8));
            return true;
          },
        ),
      ),
      GoRoute(path: '/plan-usage', builder: (context, state) => const Scaffold(body: Text('PLAN'))),
      GoRoute(path: '/privacy', builder: (context, state) => const Scaffold(body: Text('PRIVACY'))),
      GoRoute(path: '/privacy-policy', builder: (context, state) => const Scaffold(body: Text('POLICY'))),
      GoRoute(path: '/login', builder: (context, state) => const Scaffold(body: Text('LOGIN'))),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('林晓雨'), findsOneWidget);
    expect(find.text('免费版'), findsOneWidget);
    expect(find.text('状态待查询'), findsNothing);
    expect(find.text('正在查询'), findsNothing);
    await tester.pump(const Duration(seconds: 8));
  });
}
