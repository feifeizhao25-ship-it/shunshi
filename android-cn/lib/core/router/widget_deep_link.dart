import '../../data/services/home_widget_bridge.dart';

/// 小组件点击后的落地路由。只接受应用内已注册路径。
class WidgetDeepLink {
  static const allowed = {'/solar', '/today', '/wellness-report', '/family'};

  static String? sanitize(String? raw) {
    if (raw == null) return null;
    var path = raw.trim();
    if (path.startsWith('shunshi://')) {
      final uri = Uri.tryParse(path);
      path = uri?.path.isNotEmpty == true ? uri!.path : '/${uri?.host ?? ''}';
    }
    if (!path.startsWith('/')) path = '/$path';
    if (allowed.contains(path)) return path;
    return null;
  }

  static Future<String?> takePendingRoute([HomeWidgetBridge? bridge]) async {
    final route = await (bridge ?? HomeWidgetBridge()).consumeLaunchRoute();
    return sanitize(route);
  }
}
