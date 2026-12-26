// ignore_for_file: unused_field
// 语音输入服务 (国内版 - SiliconFlow ASR)
// 不依赖 Google 服务，兼容华为/小米等国产手机

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'voice_path_io.dart' if (dart.library.html) 'voice_path_web.dart';
import 'web_speech.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import '../network/session.dart';
import '../../core/config/app_config.dart';
import '../../core/network/domestic_headers.dart';

/// 语音输入服务
abstract class VoiceInput {
  String get errorMsg;
  Future<bool> startRecording();
  Future<String?> stopAndRecognize();
  Future<void> cancel();
}

class VoiceService implements VoiceInput, LateVoiceFailure {
  static final VoiceService _instance = VoiceService._();
  factory VoiceService() => _instance;
  VoiceService._() {
    _web.onDenied = (message) {
      _isListening = false;
      _errorMsg = message;
      onLateFailure?.call(message);
    };
  }

  @override
  void Function(String message)? onLateFailure;

  final _recorder = AudioRecorder();
  static String _baseUrl = normalizeApiBaseUrl(AppConfig.apiBaseUrl);
  final _dio = withDomesticHeaders(Dio(BaseOptions(
    baseUrl: _baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 30),
    headers: {'ngrok-skip-browser-warning': 'true'},
  )));

  bool _isListening = false;
  String _lastWords = '';
  String _errorMsg = '';
  String _recordPath = '';
  bool _webMode = false;
  final _web = WebSpeechSession(
    localeId: 'zh_CN',
    permissionMessage: '请授予麦克风权限',
    unavailableMessage: '当前浏览器不支持语音识别，请改用文字，或换用支持语音的浏览器。',
    emptyMessage: '未识别到语音内容',
    missedMessage: '没有听清，请再说一遍',
  );

  /// 是否正在录音
  bool get isListening => _isListening;

  /// 最近识别结果
  String get lastWords => _lastWords;

  /// 错误信息
  String get errorMsg => _errorMsg;

  /// 是否有录音权限
  Future<bool> _checkPermission() async {
    final has = await _recorder.hasPermission();
    if (!has) {
      _errorMsg = '请授予麦克风权限';
    }
    return has;
  }

  /// 开始录音
  Future<bool> startRecording() async {
    if (kIsWeb) {
      _webMode = true;
      final ok = await _web.start();
      _isListening = ok;
      _errorMsg = ok ? '' : _web.errorMsg;
      return ok;
    }
    try {
      if (await _recorder.isRecording()) return true;
      if (!await _checkPermission()) return false;

      final dir = await getTemporaryDirectory();
      _recordPath = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.aac';
      await _recorder.start(const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 16000,
        numChannels: 1,
      ), path: _recordPath);
      _isListening = true;
      _errorMsg = '';
      return true;
    } catch (e) {
      _errorMsg = '录音启动失败，请检查麦克风权限后重试';
      debugPrint('[VoiceService] startRecording error: $e');
      return false;
    }
  }

  /// 停止录音并识别
  /// 返回识别出的文字，失败返回 null
  Future<String?> stopAndRecognize() async {
    if (_webMode) {
      _isListening = false;
      final text = await _web.stop();
      if (text == null || text.trim().isEmpty) {
        _errorMsg = _web.errorMsg.isEmpty ? '未识别到语音内容' : _web.errorMsg;
        return null;
      }
      _lastWords = text;
      _errorMsg = '';
      return text;
    }
    try {
      _isListening = false;
      if (!(await _recorder.isRecording())) {
        _errorMsg = '录音已停止，请重新录音';
        return null;
      }

      final path = await _recorder.stop();
      if (path == null || path.isEmpty) {
        _errorMsg = '录音保存失败';
        return null;
      }

      if (!await voiceFileUsable(path)) {
        _errorMsg = '录音太短，请按住说话';
        return null;
      }

      return await _recognizeFile(path);
    } catch (e) {
      _errorMsg = '语音识别失败，请重新录音或输入文字';
      debugPrint('[VoiceService] stopAndRecognize error: $e');
      return null;
    } finally {
      try {
        if (_recordPath.isNotEmpty) await deleteVoiceFile(_recordPath);
      } catch (_) {}
    }
  }

  /// 用 SiliconFlow ASR 识别音频文件
  Future<String?> _recognizeFile(String path) async {
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(path, filename: 'voice.aac'),
        'model': 'sensevoice',
      });

      final response = await withSessionAuth(Dio(BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'ngrok-skip-browser-warning': 'true'},
      ))).post(
        '/api/v1/speech/asr',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );

      if (response.statusCode == 200) {
        final data = response.data as Map<String, dynamic>;
        final text = data['text'] as String? ?? '';
        if (text.isNotEmpty) {
          _lastWords = text;
          return text;
        }
        _errorMsg = '未识别到语音内容';
        return null;
      } else {
        _errorMsg = '识别失败 (${response.statusCode})';
        return null;
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
        _errorMsg = '网络连接失败，请检查网络';
      } else {
        _errorMsg = '识别服务异常';
      }
      debugPrint('[VoiceService] _recognizeFile error: ${e.message}');
      return null;
    } catch (e) {
      _errorMsg = '语音识别失败，请重新录音或输入文字';
      debugPrint('[VoiceService] _recognizeFile error: $e');
      return null;
    } finally {
      try {
        await deleteVoiceFile(path);
      } catch (_) {}
    }
  }

  /// 停止录音（不识别）
  Future<void> stopListening() async {
    _isListening = false;
    if (await _recorder.isRecording()) {
      await _recorder.stop();
    }
  }

  /// 取消录音
  Future<void> cancel() async {
    if (_webMode) {
      _webMode = false;
      _isListening = false;
      await _web.cancel();
      return;
    }
    _isListening = false;
    if (await _recorder.isRecording()) {
      await _recorder.stop();
    }
    try {
      if (_recordPath.isNotEmpty) await deleteVoiceFile(_recordPath);
    } catch (_) {}
  }

  /// 重置
  void reset() {
    _lastWords = '';
    _errorMsg = '';
  }

  /// 旧接口兼容
  @Deprecated('使用 startRecording + stopAndRecognize')
  Future<bool> startListening({Function(String)? onResult}) async {
    final ok = await _checkPermission();
    if (!ok) return false;
    return await startRecording();
  }

  /// 总是可用（SiliconFlow ASR）
  bool get isAvailable => true;
}
