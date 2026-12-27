import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/core/network/domestic_headers.dart';
import 'package:shunshi/data/models/family_relation.dart';
import 'package:shunshi/data/models/share_poster_payload.dart';
import 'package:shunshi/data/network/session.dart';
import 'package:shunshi/data/storage/storage_manager.dart';
import 'package:shunshi/presentation/pages/chat/chat_api.dart';
import 'package:shunshi/presentation/pages/library/wellness_library_page.dart';
import 'package:shunshi/presentation/pages/settings/notification_settings_page.dart';
import 'package:shunshi/presentation/widgets/share_poster_sheet.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);
  final ResponseBody Function(RequestOptions options) reply;
  final calls = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    return reply(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, [int status = 200]) {
  return ResponseBody.fromString(jsonEncode(body), status, headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('家庭关系英文枚举全部映射成中文', () {
    expect(familyRelationLabel('parent'), '父母');
    expect(familyRelationLabel('father'), '父亲');
    expect(familyRelationLabel('mother'), '母亲');
    expect(familyRelationLabel('spouse'), '配偶');
    expect(familyRelationLabel('child'), '子女');
    expect(familyRelationLabel('elder'), '长辈');
    expect(familyRelationLabel('friend'), '亲友');
    expect(familyRelationLabel('other'), '家人');
    expect(familyRelationLabel('母亲'), '母亲');
  });

  test('家庭关怀海报副标题与摘要不重复，且不露出英文关系', () {
    final payload = SharePosterPayload.fromFamilyCare({
      'term': '冬至',
      'relation': 'parent',
      'member_name': '张三',
    });
    expect(payload.subtitle, '给父母的日常关怀');
    expect(payload.summary, isNot(payload.subtitle));
    expect(payload.subtitle.contains('parent'), isFalse);
    expect(payload.summary.contains('parent'), isFalse);
  });

  test('对话请求带上国内市场头', () async {
    final adapter = _Adapter((_) => _json({
          'text': '今天可以把作息放慢一点。',
          'sources': ['节气'],
        }));
    final dio = Dio(BaseOptions(baseUrl: 'https://local.test'))..httpClientAdapter = adapter;
    await sendChat(dio, 'token', '今天怎么安排');
    expect(adapter.calls.single.headers['X-App-Market'], 'cn');
    expect(adapter.calls.single.headers['Authorization'], 'Bearer token');
  });

  test('会话拦截器给自建 Dio 补上国内市场头', () async {
    SharedPreferences.setMockInitialValues({});
    await StorageManager.init();
    final adapter = _Adapter((_) => _json({'ok': true}));
    final dio = withSessionAuth(Dio(BaseOptions(baseUrl: 'http://x.test')))..httpClientAdapter = adapter;
    await dio.get('/a');
    expect(adapter.calls.single.headers['X-App-Market'], 'cn');
  });

  test('提醒时间使用 24 小时制，不出现 AM/PM', () {
    expect(formatDomesticReminderTime(const TimeOfDay(hour: 8, minute: 0)), '08:00');
    expect(formatDomesticReminderTime(const TimeOfDay(hour: 21, minute: 30)), '21:30');
  });

  test('国内双端自建 Dio 都接入国内市场头', () {
    for (final root in ['lib', '../android-cn/lib']) {
      final files = Directory(root).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
      for (final file in files) {
        final src = file.readAsStringSync();
        if (!src.contains('Dio(')) continue;
        final covered = src.contains('withDomesticHeaders(') ||
            src.contains('withSessionAuth(') ||
            src.contains('domesticRequestHeaders(');
        expect(covered, isTrue, reason: '${file.path} 自建 Dio 未接入国内市场头');
      }
    }
  });

  testWidgets('养生文库 401 显示中文错误和重试，而不是空态', (tester) async {
    SharedPreferences.setMockInitialValues({'auth_token': 'local-test'});
    await StorageManager.init();
    var hits = 0;
    final adapter = _Adapter((options) {
      hits += 1;
      return _json({'detail': 'unauthorized'}, 401);
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://local.test'))..httpClientAdapter = adapter;
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: WellnessLibraryPage(client: dio)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('library-error')), findsOneWidget);
    expect(find.textContaining('登录后才能查看养生文库'), findsOneWidget);
    expect(find.text('这个分类下还没有内容'), findsNothing);
    expect(adapter.calls.single.headers['Authorization'], 'Bearer local-test');
    expect(adapter.calls.single.headers['X-App-Market'], 'cn');
    await tester.tap(find.byKey(const Key('library-retry')));
    await tester.pumpAndSettle();
    expect(hits, 2);
  });

  testWidgets('海报弹窗只保留一个下载主按钮和复制文字', (tester) async {
    final payload = SharePosterPayload.fromFamilyCare({'term': '冬至', 'relation': 'parent'});
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => SharePosterSheet.show(context, payload),
            child: const Text('打开海报'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('打开海报'));
    await tester.pumpAndSettle();
    expect(find.text('再次下载图片'), findsNothing);
    expect(find.byKey(const Key('share-poster-download')), findsNothing);
    expect(find.byKey(const Key('share-poster-copy')), findsOneWidget);
    expect(find.text('给父母的日常关怀'), findsOneWidget);
    expect(find.textContaining('日常关怀摘要'), findsOneWidget);
  });

  test('国内请求头固定市场为 cn', () {
    expect(domesticRequestHeaders()['X-App-Market'], 'cn');
  });
}
