import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/data/storage/local_session.dart';
import 'package:shunshi/data/storage/storage_manager.dart';

String _jwt(String sub) {
  String b64(Map<String, Object?> value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${b64({'alg': 'HS256', 'typ': 'JWT'})}.${b64({'sub': sub, 'type': 'access'})}.sig';
}

class _Adapter implements HttpClientAdapter {
  _Adapter({this.fail = false});

  final bool fail;
  final List<RequestOptions> calls = [];
  String? tokenDuringRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    tokenDuringRequest = StorageManager.user.getToken();
    if (fail) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromString(
      '{"success":true}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> boot(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    await StorageManager.init();
  }

  test('logout posts /api/v1/auth/logout before clearing the local token', () async {
    final token = _jwt('u-1');
    await boot({
      'auth_token': token,
      'user_name': '甲',
      'theme_mode': 'dark',
    });
    final adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://x.test'))..httpClientAdapter = adapter;

    await endLocalSession(client: dio);

    expect(adapter.calls, hasLength(1));
    expect(adapter.calls.single.method, 'POST');
    expect(adapter.calls.single.uri.path, '/api/v1/auth/logout');
    expect(adapter.calls.single.headers['Authorization'], 'Bearer $token');
    expect(adapter.tokenDuringRequest, token);
    expect(StorageManager.user.getToken(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_name'), isNull);
    expect(prefs.getString('theme_mode'), 'dark');
  });

  test('logout clears constitution and health caches so the next account cannot see them', () async {
    await boot({
      'auth_token': _jwt('u-cache'),
      'constitution_name': '气虚质',
      'constitution_scores': '{"qi": 12}',
      'health_sync_steps': 4321,
      'health_sync_sleep_minutes': 390,
      'theme_mode': 'dark',
    });
    await endLocalSession(client: Dio(BaseOptions(baseUrl: 'http://x.test'))..httpClientAdapter = _Adapter());
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('constitution_name'), isNull);
    expect(prefs.getString('constitution_scores'), isNull);
    expect(prefs.getInt('health_sync_steps'), isNull);
    expect(prefs.getInt('health_sync_sleep_minutes'), isNull);
    expect(prefs.getString('theme_mode'), 'dark');
  });

  test('network failure still clears the local session', () async {
    final token = _jwt('u-2');
    await boot({'auth_token': token, 'user_name': '乙'});
    final adapter = _Adapter(fail: true);
    final dio = Dio(BaseOptions(baseUrl: 'http://x.test'))..httpClientAdapter = adapter;

    await endLocalSession(client: dio);

    expect(adapter.calls, hasLength(1));
    expect(adapter.calls.single.uri.path, '/api/v1/auth/logout');
    expect(StorageManager.user.getToken(), isNull);
    expect((await SharedPreferences.getInstance()).getString('user_name'), isNull);
  });

  test('logout posts exactly one /api/v1/auth/logout with or without /api/v1 on the base', () async {
    const bases = <String>[
      'http://x.test',
      'http://x.test/',
      'http://x.test/api/v1',
      'http://x.test/api/v1/',
    ];
    for (final base in bases) {
      final token = _jwt('u-base');
      await boot({'auth_token': token, 'user_name': '丁'});
      final adapter = _Adapter();
      final dio = Dio(BaseOptions(baseUrl: base))..httpClientAdapter = adapter;

      await endLocalSession(client: dio);

      expect(adapter.calls, hasLength(1), reason: base);
      expect(adapter.calls.single.method, 'POST', reason: base);
      expect(adapter.calls.single.uri.path, '/api/v1/auth/logout', reason: base);
      expect(
        adapter.calls.single.uri.toString(),
        'http://x.test/api/v1/auth/logout',
        reason: base,
      );
      expect(adapter.calls.single.uri.toString(), isNot(contains('/api/v1/api/v1')), reason: base);
      expect(StorageManager.user.getToken(), isNull, reason: base);
    }
  });

  test('no local token skips the logout request and still clears account keys', () async {
    await boot({'user_name': '丙'});
    final adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://x.test'))..httpClientAdapter = adapter;

    await endLocalSession(client: dio);

    expect(adapter.calls, isEmpty);
    expect((await SharedPreferences.getInstance()).getString('user_name'), isNull);
  });
}
