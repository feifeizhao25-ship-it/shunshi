import 'package:dio/dio.dart';
import '../storage/storage_manager.dart';
import '../../core/config/app_config.dart';
import '../../core/network/domestic_headers.dart';

/// API 错误类型
enum ApiErrorType { network, server, unauthorized, timeout, unknown }

/// API 错误
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final ApiErrorType type;

  ApiException(
    this.message, {
    this.statusCode,
    this.type = ApiErrorType.unknown,
  });

  @override
  String toString() => message;
}

/// 自动检测 baseUrl：模拟器用 10.0.2.2，真机用局域网 IP
class ApiClient {
  static final String _realDeviceUrl = normalizeApiBaseUrl(AppConfig.apiBaseUrl);

  static String baseUrl = _realDeviceUrl;

  /// 自动检测网络环境（仅模拟器需要）
  static Future<void> detectBaseUrl() async {
    // 网页和当前客户端都使用编译时配置的地址，不再探测模拟器网卡。
    baseUrl = _realDeviceUrl;
  }

  late final Dio _dio;

  static String _versionedPath(String path) => versionedApiPath(path);

  ApiClient() {
    // baseUrl 可能在 main() 中已通过 detectBaseUrl() 设置
    _dio = withDomesticHeaders(Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
      ),
    ));

    // 添加拦截器
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // ngrok 免费版跳过浏览器警告
          options.headers['ngrok-skip-browser-warning'] = 'true';
          options.headers.addAll(domesticRequestHeaders());
          // 自动添加 Token。存储未就绪时不要让整次请求失败。
          String? token;
          try {
            token = StorageManager.user.getToken();
          } catch (_) {}
          if (token != null && token.trim().isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401) {
            // Token 过期 → 尝试刷新
            try {
              final refreshToken = StorageManager.user.getRefreshToken();
              if (refreshToken == null) return handler.next(error);
              final resp = await withDomesticHeaders(Dio(BaseOptions(baseUrl: baseUrl))).post(
                '/api/v1/auth/refresh',
                data: {'refresh_token': refreshToken},
              );
              if (resp.data is Map && resp.data['data'] != null) {
                final newToken =
                    resp.data['data']['token'] ??
                    resp.data['data']['access_token'];
                final newRefresh = resp.data['data']['refresh_token'];
                if (newToken != null) {
                  await StorageManager.user.saveToken(newToken);
                  if (newRefresh != null)
                    await StorageManager.user.saveRefreshToken(newRefresh);
                  // 重试原请求
                  error.requestOptions.headers['Authorization'] =
                      'Bearer $newToken'; // zh-gate:allow HTTP 头
                  return handler.resolve(
                    await _dio.fetch(error.requestOptions),
                  );
                }
              }
            } catch (_) {}
          }
          return handler.next(error);
        },
      ),
    );
  }

  /// GET 请求
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) async {
    return await _dio.get(
      _versionedPath(path),
      queryParameters: queryParameters,
      options: headers == null ? null : Options(headers: headers),
    );
  }

  /// POST 请求
  Future<Response> post(String path, {dynamic data, Map<String, dynamic>? headers}) async {
    return await _dio.post(
      _versionedPath(path),
      data: data,
      options: headers == null ? null : Options(headers: headers),
    );
  }

  /// PUT 请求
  Future<Response> put(String path, {dynamic data}) async {
    return await _dio.put(_versionedPath(path), data: data);
  }

  /// DELETE 请求
  Future<Response> delete(String path) async {
    return await _dio.delete(_versionedPath(path));
  }
}

/// 网络状态
class NetworkStatus {
  final bool isConnected;
  final String? type;

  NetworkStatus({required this.isConnected, this.type});
}

/// API 结果
class ApiResult<T> {
  final T? data;
  final String? error;
  final bool success;

  ApiResult.success(this.data) : success = true, error = null;
  ApiResult.failure(this.error) : success = false, data = null;
}
