import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/cache/cache_service.dart';
import '../../core/config/app_config.dart';
import '../../core/storage/token_storage.dart';
import '../network/session.dart';
import '../services/health_sync_service.dart';
import '../models/home_widget_snapshot.dart';
import '../services/home_widget_bridge.dart';
import 'storage_manager.dart';
import '../../core/network/domestic_headers.dart';

const accountScopedKeys = <String>[
  'profile_completed',
  'user_name',
  'user_gender',
  'user_birth_year',
  'user_constitution',
  'user_health_concerns',
  'user_concerns',
  'user_phone',
  'constitution_type',
  'constitution_name',
  'constitution_secondary',
  'constitution_scores',
  'constitution_test_date',
  'constitution_result_id',
  'checkin_days',
  'checkin_streak',
  'health_sync_authorized',
  'health_sync_date',
  'health_sync_steps',
  'health_sync_sleep_minutes',
  'health_sync_updated_at',
];

const _accountKeyPrefixes = <String>[
  'constitution_',
  'health_sync_',
  'chat_v2_',
  'cache_',
];

/// 清掉当前账号留在本机和内存里的记录，避免下一个账号看到上一个人的数据。
Future<void> clearAccountLocalCaches() async {
  try {
    await cacheService.invalidateAll();
  } catch (_) {}
  try {
    await HealthSyncService().clearLocalCache();
  } catch (_) {}
  try {
    await HomeWidgetBridge().publish(HomeWidgetSnapshot.unsigned());
  } catch (_) {}
  final prefs = await SharedPreferences.getInstance();
  for (final key in accountScopedKeys) {
    await prefs.remove(key);
  }
  for (final key in prefs.getKeys().toList()) {
    if (_accountKeyPrefixes.any(key.startsWith)) {
      await prefs.remove(key);
    }
  }
}

/// 退出登录时清掉这个账号留在本机的身份。
///
/// 先尽力通知服务端作废当前令牌（POST /api/v1/auth/logout）。网络失败不阻止本机退出。
/// 不清除首次引导标记，下一次打开仍停在登录页，而不是再看一遍介绍。
/// 下一个游客拿不到上一个人的昵称、关注和令牌。
Future<void> endLocalSession({Dio? client}) async {
  try {
    await revokeServerSession(client: client);
  } catch (_) {}
  try {
    await tokenStorage.clearTokens();
  } catch (_) {}
  try {
    await StorageManager.user.clear();
  } catch (_) {}
  await clearAccountLocalCaches();
}

/// 在清掉本机令牌之前，用仍有效的会话调用 POST /api/v1/auth/logout。
///
/// 没有令牌时不发请求。调用方负责吞掉网络错误，避免挡住本机退出。
Future<void> revokeServerSession({Dio? client}) async {
  final token = StorageManager.user.getToken();
  if (token == null || token.trim().isEmpty) return;
  // 与 ApiClient 一样先归一成源站。基址已含 /api/v1 时不能再拼一次，否则注销 404，令牌不会作废。
  final origin = normalizeApiBaseUrl(client?.options.baseUrl ?? AppConfig.apiBaseUrl);
  final dio = withSessionAuth(
    client ??
        withDomesticHeaders(Dio(
          BaseOptions(
            baseUrl: origin,
            connectTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 8),
          ),
        )),
  );
  await dio.post(resolveVersionedApiUrl(origin, '/auth/logout'));
}
