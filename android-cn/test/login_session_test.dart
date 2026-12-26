import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/data/storage/login_session.dart';
import 'package:shunshi/data/storage/storage_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('persistLoginSession stores token, nickname and login flag', () async {
    SharedPreferences.setMockInitialValues({});
    await StorageManager.init();
    final token = await persistLoginSession({
      'access_token': 'abc',
      'data': {
        'refresh_token': 'r1',
        'user': {'id': 'u1', 'name': '林晓雨'},
      },
    });
    expect(token, 'abc');
    final session = await readLocalAccountSession();
    expect(session.loggedIn, isTrue);
    expect(session.token, 'abc');
    expect(session.userInfoJson, contains('林晓雨'));
    expect(session.userName, '林晓雨');
  });

  test('nested token-only body still marks the session signed in', () async {
    SharedPreferences.setMockInitialValues({});
    await StorageManager.init();
    final token = await persistLoginSession({
      'data': {'token': 'nested-token'},
    });
    expect(token, 'nested-token');
    expect((await readLocalAccountSession()).loggedIn, isTrue);
  });
}
