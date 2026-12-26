import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_config.dart';
import '../models/home_widget_snapshot.dart';
import '../network/session.dart';
import '../../core/network/domestic_headers.dart';

/// Home Widget 数据桥接：把 App 真实状态写入系统小组件可读存储。
class HomeWidgetBridge {
  HomeWidgetBridge({Dio? client, MethodChannel? channel})
      : _dio = client ??
            withDomesticHeaders(Dio(BaseOptions(
              baseUrl: normalizeApiBaseUrl(AppConfig.apiBaseUrl),
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 15),
            ))),
        _channel = channel ?? const MethodChannel('com.shunshi.app/home_widget');

  final Dio _dio;
  final MethodChannel _channel;

  static const channelName = 'com.shunshi.app/home_widget';

  Future<HomeWidgetSnapshot> fetchSnapshot() async {
    try {
      String? token;
      try {
        token = await ensureSessionToken(_dio);
      } catch (_) {}
      final res = await _dio.get(
        '/api/v1/widget/data/today',
        options: Options(headers: {if (token != null) 'Authorization': 'Bearer $token'}),
      );
      if (res.data is Map && res.data['data'] is Map) {
        return HomeWidgetSnapshot.fromApi(Map<String, dynamic>.from(res.data['data'] as Map));
      }
    } catch (_) {}
    return HomeWidgetSnapshot.unsigned();
  }

  Future<void> publish(HomeWidgetSnapshot snapshot) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('saveSnapshot', snapshot.toBridgeMap());
      await _channel.invokeMethod('reloadWidgets');
    } on MissingPluginException {
      // 网页、测试或尚未接入原生桥时保持静默，不影响主流程。
    } catch (_) {}
  }

  Future<void> syncFromApp() async {
    final snapshot = await fetchSnapshot();
    await publish(snapshot);
  }

  Future<String?> consumeLaunchRoute() async {
    if (kIsWeb) return null;
    try {
      final route = await _channel.invokeMethod<String>('consumeLaunchRoute');
      if (route == null || route.trim().isEmpty) return null;
      return route.trim();
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }
}
