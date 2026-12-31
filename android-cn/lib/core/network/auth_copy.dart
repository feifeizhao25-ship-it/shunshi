import 'package:dio/dio.dart';

/// 国内版未登录或令牌失效时的统一提示。
const String kPleaseLogin = '请先登录';

bool isUnauthorizedError(Object error) {
  if (error is DioException) {
    return error.response?.statusCode == 401;
  }
  return false;
}

/// 401 一律提示「请先登录」，其它失败才用页面自己的兜底文案。
String friendlyApiError(Object error, {required String fallback}) {
  if (isUnauthorizedError(error)) return kPleaseLogin;
  return fallback;
}
