import 'package:shared_preferences/shared_preferences.dart';

import '../network/session.dart';
import 'local_session.dart';
import 'storage_manager.dart';

/// 把登录接口的两种响应形状收成本机登录态。
///
/// 登录页以前只写了令牌，没有写 `user_info` / `is_logged_in`。个人中心还能靠
/// 令牌认出已登录，设置页却只在账户接口返回后才改顶部状态；一旦读取失败或
/// 仍在等待，顶部就会一直停在「未登录」。
Map<String, dynamic> asStringKeyMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

String? tokenFromLoginBody(Map<String, dynamic> data) {
  final nested = asStringKeyMap(data['data']);
  for (final value in [
    data['access_token'],
    data['token'],
    nested['access_token'],
    nested['token'],
  ]) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

Map<String, dynamic>? userFromLoginBody(Map<String, dynamic> data) {
  final nested = asStringKeyMap(data['data']);
  final user = nested['user'] ?? data['user'];
  if (user is Map) return Map<String, dynamic>.from(user);
  return null;
}

Future<String?> persistLoginSession(dynamic body, {String? phone}) async {
  final data = asStringKeyMap(body);
  final token = tokenFromLoginBody(data);
  final prefs = await SharedPreferences.getInstance();
  final previousId = currentUserId();
  final nextId = token == null ? null : userIdFromToken(token);
  if (previousId != null && nextId != null && previousId != nextId) {
    await clearAccountLocalCaches();
  }
  if (token != null) {
    await StorageManager.user.saveToken(token);
    await StorageManager.user.setLoggedIn(true);
    await prefs.setString('auth_token', token);
    await prefs.setBool('is_logged_in', true);
  }
  final nested = asStringKeyMap(data['data']);
  final refresh = nested['refresh_token'] ?? data['refresh_token'];
  if (refresh is String && refresh.trim().isNotEmpty) {
    await StorageManager.user.saveRefreshToken(refresh.trim());
  }
  final user = userFromLoginBody(data);
  if (user != null) {
    await StorageManager.user.saveUserInfo(user);
    final name = (user['nickname'] ?? user['name'])?.toString().trim() ?? '';
    if (name.isNotEmpty) {
      await prefs.setString('user_name', name);
    }
  }
  if (phone != null && phone.trim().isNotEmpty) {
    await prefs.setString('user_phone', phone.trim());
  }
  return token;
}

/// 设置页、个人中心共用的本机登录判断。令牌优先，其次才看登录标记。
Future<({bool loggedIn, String token, String? userInfoJson, String? userName})>
    readLocalAccountSession() async {
  final prefs = await SharedPreferences.getInstance();
  var token = (prefs.getString('auth_token') ?? '').trim();
  if (token.isEmpty) {
    try {
      token = (StorageManager.user.getToken() ?? '').trim();
    } catch (_) {}
  }
  var loggedInFlag = prefs.getBool('is_logged_in') ?? false;
  if (!loggedInFlag) {
    try {
      loggedInFlag = StorageManager.user.isLoggedIn();
    } catch (_) {}
  }
  return (
    loggedIn: token.isNotEmpty || loggedInFlag,
    token: token,
    userInfoJson: prefs.getString('user_info'),
    userName: prefs.getString('user_name'),
  );
}
