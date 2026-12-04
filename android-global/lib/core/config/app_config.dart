/// 应用编译时配置
/// 通过 --dart-define 在构建时注入，开发环境回退至本地地址。
///
/// 用法示例:
///   flutter run --dart-define=API_BASE_URL=https://api.seasonsapp.com
///   flutter build android --dart-define=API_BASE_URL=https://api.seasonsapp.com \
///                          --dart-define=APP_VARIANT=android-global
class AppConfig {
  AppConfig._();

  // ─── API ──────────────────────────────────────────────────────────────────
  /// 后端服务源地址（不含 /api/v1）
  /// Injected at build time (--dart-define=API_BASE_URL=https://...); empty when not supplied.
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// 兼容旧调用点；保持编译时环境注入一致。
  static const String baseUrl = apiBaseUrl;

  // ─── 应用变体 ──────────────────────────────────────────────────────────────
  /// 平台变体标识（ios-cn / android-cn / ios-global / android-global）
  static const String appVariant = String.fromEnvironment(
    'APP_VARIANT',
    defaultValue: 'android-global',
  );

  /// Body Types and Pressure Points stay in the international library code,
  /// but are hidden until a product decision turns this on.
  /// `--dart-define=SHOW_TCM_LIBRARY_CATEGORIES=true`
  static const bool showTcmLibraryCategories = bool.fromEnvironment(
    'SHOW_TCM_LIBRARY_CATEGORIES',
    defaultValue: false,
  );

  // ─── 环境 ──────────────────────────────────────────────────────────────────
  /// 是否为正式发布（AOT 编译）
  static const bool isProduction = bool.fromEnvironment('dart.vm.product');

  /// 是否为调试模式
  static bool get isDebug => !isProduction;

  // ─── 超时 ──────────────────────────────────────────────────────────────────
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration sendTimeout = Duration(seconds: 30);
}
