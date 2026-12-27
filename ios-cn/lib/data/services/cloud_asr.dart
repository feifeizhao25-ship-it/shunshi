import 'package:dio/dio.dart';

import '../../core/config/app_config.dart';
import '../../core/network/domestic_headers.dart';
import '../network/session.dart';

/// 把本地录音上传到国内语音识别接口。密钥只在服务器，客户端不持有。
class CloudAsrClient {
  CloudAsrClient({Dio? dio, String? baseUrl})
      : _dio = dio ??
            withSessionAuth(Dio(BaseOptions(
              baseUrl: normalizeApiBaseUrl(baseUrl ?? AppConfig.apiBaseUrl),
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 45),
              headers: {
                'ngrok-skip-browser-warning': 'true',
                ...domesticRequestHeaders(),
              },
            )));

  final Dio _dio;

  Future<CloudAsrResult> transcribeFile(String path, {String filename = 'voice.wav'}) async {
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(path, filename: filename),
      });
      return _parse(await _dio.post('/api/v1/speech/asr', data: form, options: Options(contentType: 'multipart/form-data')));
    } on DioException catch (e) {
      return CloudAsrResult.fail(_dioMessage(e));
    } catch (_) {
      return CloudAsrResult.fail('语音识别失败，请重新录音或输入文字');
    }
  }

  Future<CloudAsrResult> transcribeBytes(List<int> bytes, {String filename = 'voice.wav'}) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      });
      return _parse(await _dio.post('/api/v1/speech/asr', data: form, options: Options(contentType: 'multipart/form-data')));
    } on DioException catch (e) {
      return CloudAsrResult.fail(_dioMessage(e));
    } catch (_) {
      return CloudAsrResult.fail('语音识别失败，请重新录音或输入文字');
    }
  }

  CloudAsrResult _parse(Response response) {
    if (response.statusCode == 200 && response.data is Map) {
      final text = ((response.data as Map)['text'] as String? ?? '').trim();
      if (text.isNotEmpty) return CloudAsrResult.ok(text);
      return CloudAsrResult.fail('未识别到语音内容');
    }
    return CloudAsrResult.fail('识别失败，请重新录音或输入文字');
  }

  String _dioMessage(DioException e) {
    final code = e.response?.statusCode;
    final detail = e.response?.data;
    final text = detail is Map ? (detail['detail']?.toString() ?? '') : (detail is String ? detail : '');
    if (code == 401) return '请先登录后再使用语音输入。';
    if (code == 413 || code == 400) {
      return text.isNotEmpty ? text : '这段录音无法识别，请缩短后再试，或改用文字输入。';
    }
    if (code == 429) {
      if (text.isNotEmpty) return text;
      return '云端语音额度不足/服务繁忙，请稍后重试或改用文字输入';
    }
    if (code == 503) {
      return text.isNotEmpty ? text : '语音识别服务尚未开通。请先改用文字输入；开通后即可把录音转成文字。';
    }
    if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
      return '网络连接失败，请检查网络';
    }
    return text.isNotEmpty ? text : '识别服务异常，请改用文字输入';
  }
}

class CloudAsrResult {
  const CloudAsrResult._(this.text, this.error);
  factory CloudAsrResult.ok(String text) => CloudAsrResult._(text, '');
  factory CloudAsrResult.fail(String error) => CloudAsrResult._(null, error);
  final String? text;
  final String error;
}
