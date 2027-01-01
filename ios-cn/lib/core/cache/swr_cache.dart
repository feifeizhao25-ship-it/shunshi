import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 先读本地缓存，再在后台刷新。解析放到 isolate，避免卡住首屏。
class SwrCache {
  static Future<Map<String, dynamic>?> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('swr:$key');
    if (raw == null || raw.isEmpty) return null;
    return compute(decodeJsonMap, raw);
  }

  static Future<void> write(String key, Map<String, dynamic> value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('swr:$key', jsonEncode(value));
  }
}

Map<String, dynamic> decodeJsonMap(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) return decoded;
  if (decoded is Map) return Map<String, dynamic>.from(decoded);
  return <String, dynamic>{};
}
