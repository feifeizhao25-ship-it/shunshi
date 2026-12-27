// 国内版语音输入：优先设备原生中文识别；华为等无 GMS / 原生不可用时，
// 自动改为本地录音并上传国内语音识别接口。网页端先走浏览器识别，不支持时同样录音上传。

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/network/domestic_headers.dart';
import 'cloud_asr.dart';
import 'voice_path_io.dart' if (dart.library.html) 'voice_path_web.dart';
import 'web_speech.dart';

abstract class VoiceInput {
  String get errorMsg;
  Future<bool> startRecording();
  Future<String?> stopAndRecognize();
  Future<void> cancel();
}

/// 可注入的原生识别，便于单测模拟「华为无系统识别服务」。
abstract class NativeSpeechEngine {
  String get errorMsg;
  Future<bool> start();
  Future<String?> stop();
  Future<void> cancel();
}

class PluginNativeSpeech implements NativeSpeechEngine {
  PluginNativeSpeech({SpeechToText? speech, this.localeId = 'zh_CN'}) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  final String localeId;
  String _transcript = '';
  String _errorMsg = '';

  @override
  String get errorMsg => _errorMsg;

  @override
  Future<bool> start() async {
    _transcript = '';
    _errorMsg = '';
    try {
      final ready = await _speech.initialize(
        onError: (error) {
          final code = error.errorMsg.toLowerCase();
          if (code.contains('not-allowed') || code.contains('permission')) {
            _errorMsg = '请授予麦克风权限';
          } else if (_errorMsg.isEmpty) {
            _errorMsg = '没有听清，请再说一遍';
          }
        },
      );
      if (!ready) {
        _errorMsg = _errorMsg.isEmpty ? '本机语音识别不可用' : _errorMsg;
        return false;
      }
      await _speech.listen(
        onResult: (result) => _transcript = result.recognizedWords,
        localeId: localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
      );
      return true;
    } catch (_) {
      _errorMsg = '本机语音识别不可用';
      return false;
    }
  }

  @override
  Future<String?> stop() async {
    try {
      await _speech.stop();
    } catch (_) {}
    final text = _transcript.trim();
    if (text.isEmpty) {
      if (_errorMsg.isEmpty) _errorMsg = '未识别到语音内容';
      return null;
    }
    _errorMsg = '';
    return text;
  }

  @override
  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (_) {}
    _transcript = '';
  }
}

class VoiceService implements VoiceInput, LateVoiceFailure {
  static final VoiceService _instance = VoiceService._();
  factory VoiceService() => _instance;
  VoiceService._()
      : _native = PluginNativeSpeech(),
        _asr = CloudAsrClient(),
        _recorder = null;

  VoiceService.detached({
    NativeSpeechEngine? native,
    CloudAsrClient? asr,
    AudioRecorder? recorder,
    WebSpeechSession? web,
  })  : _native = native ?? PluginNativeSpeech(),
        _asr = asr ?? CloudAsrClient(),
        _recorder = recorder,
        _webOverride = web;

  @override
  void Function(String message)? onLateFailure;

  final NativeSpeechEngine _native;
  final CloudAsrClient _asr;
  AudioRecorder? _recorder;
  AudioRecorder? recorderOrNull() => _recorder;

  /// 录音插件在构造时就会异步创建原生实例。测试环境没有插件时，这个失败不能漏成未捕获异常。
  Future<AudioRecorder?> recorderReady() async {
    if (_recorder != null) return _recorder;
    final ready = Completer<AudioRecorder?>();
    runZonedGuarded(() async {
      final created = AudioRecorder();
      try {
        await created.hasPermission();
        if (!ready.isCompleted) ready.complete(created);
      } catch (_) {
        if (!ready.isCompleted) ready.complete(null);
      }
    }, (_, __) {
      if (!ready.isCompleted) ready.complete(null);
    });
    final created = await ready.future;
    if (created == null) {
      _errorMsg = '无法使用麦克风，请检查权限后重试，或改用文字输入。';
      return null;
    }
    _recorder = created;
    return _recorder;
  }
  WebSpeechSession? _webOverride;

  late final WebSpeechSession _web = _webOverride ??
      WebSpeechSession(
        localeId: 'zh_CN',
        permissionMessage: '请授予麦克风权限',
        unavailableMessage: '当前浏览器不支持语音识别，将改为录音后上传识别。',
        emptyMessage: '未识别到语音内容',
        missedMessage: '没有听清，请再说一遍',
      );

  bool _isListening = false;
  String _lastWords = '';
  String _errorMsg = '';
  String _recordPath = '';
  _CaptureMode _mode = _CaptureMode.idle;

  bool get isListening => _isListening;
  String get lastWords => _lastWords;
  @override
  String get errorMsg => _errorMsg;
  bool get isAvailable => true;

  Future<bool> _ensureMic() async {
    try {
      final rec = await recorderReady();
      if (rec == null) {
        _errorMsg = _errorMsg.isEmpty ? '无法使用麦克风，请检查权限后重试，或改用文字输入。' : _errorMsg;
        return false;
      }
      final has = await rec.hasPermission();
      if (!has) _errorMsg = '请授予麦克风权限';
      return has;
    } catch (_) {
      _errorMsg = '无法使用麦克风，请检查权限后重试，或改用文字输入。';
      return false;
    }
  }

  @override
  Future<bool> startRecording() async {
    _errorMsg = '';
    if (kIsWeb) return _startWeb();
    return _startHandset();
  }

  Future<bool> _startHandset() async {
    final nativeOk = await _native.start();
    if (nativeOk) {
      _mode = _CaptureMode.native;
      _isListening = true;
      return true;
    }
    // 华为等无 GMS 设备：系统识别服务连不上，改为本地录音再上传。
    if (!await _ensureMic()) return false;
    try {
      final rec = await recorderReady();
      if (rec == null) return false;
      if (await rec.isRecording()) return true;
      final dir = await getTemporaryDirectory();
      _recordPath = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.wav';
      await rec.start(
        const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1),
        path: _recordPath,
      );
      _mode = _CaptureMode.record;
      _isListening = true;
      _errorMsg = '';
      return true;
    } catch (e) {
      _errorMsg = '本机语音识别不可用，录音也未能开始。请检查麦克风权限后重试，或改用文字输入。';
      debugPrint('[VoiceService] record fallback failed: $e');
      return false;
    }
  }

  Future<bool> _startWeb() async {
    _web.onDenied = (message) {
      _isListening = false;
      _errorMsg = message;
      onLateFailure?.call(message);
    };
    final nativeOk = await _web.start();
    if (nativeOk) {
      _mode = _CaptureMode.webNative;
      _isListening = true;
      return true;
    }
    if (!await _ensureMic()) {
      _errorMsg = _web.errorMsg.isEmpty ? '请授予麦克风权限' : _web.errorMsg;
      return false;
    }
    try {
      final rec = await recorderReady();
      if (rec == null) return false;
      _recordPath = 'voice_${DateTime.now().millisecondsSinceEpoch}.wav';
      await rec.start(
        const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1),
        path: _recordPath,
      );
      _mode = _CaptureMode.record;
      _isListening = true;
      return true;
    } catch (e) {
      _errorMsg = _web.errorMsg.isEmpty
          ? '当前浏览器不支持语音识别，录音上传也未能开始。请改用文字，或换用支持语音的浏览器。'
          : _web.errorMsg;
      debugPrint('[VoiceService] web record fallback failed: $e');
      return false;
    }
  }

  @override
  Future<String?> stopAndRecognize() async {
    _isListening = false;
    try {
      if (_mode == _CaptureMode.native) {
        final text = await _native.stop();
        if (text != null && text.trim().isNotEmpty) {
          _lastWords = text.trim();
          _errorMsg = '';
          return _lastWords;
        }
        _errorMsg = _native.errorMsg.isEmpty ? '未识别到语音内容' : _native.errorMsg;
        return null;
      }
      if (_mode == _CaptureMode.webNative) {
        final text = await _web.stop();
        if (text != null && text.trim().isNotEmpty) {
          _lastWords = text.trim();
          _errorMsg = '';
          return _lastWords;
        }
        _errorMsg = _web.errorMsg.isEmpty ? '未识别到语音内容' : _web.errorMsg;
        return null;
      }
      if (_mode == _CaptureMode.record) {
        return await _stopRecordingAndUpload();
      }
      _errorMsg = '录音已停止，请重新录音';
      return null;
    } catch (e) {
      _errorMsg = '语音识别失败，请重新录音或输入文字';
      debugPrint('[VoiceService] stopAndRecognize error: $e');
      return null;
    } finally {
      _mode = _CaptureMode.idle;
    }
  }

  Future<String?> _stopRecordingAndUpload() async {
    final rec = recorderOrNull();
    if (rec == null || !(await rec.isRecording())) {
      _errorMsg = '录音已停止，请重新录音';
      return null;
    }
    final path = await rec.stop();
    if (path == null || path.isEmpty) {
      _errorMsg = '录音保存失败';
      return null;
    }
    if (!kIsWeb && !await voiceFileUsable(path)) {
      _errorMsg = '录音太短，请按住说话';
      await deleteVoiceFile(path);
      return null;
    }
    final result = kIsWeb
        ? await _uploadWebBlob(path)
        : await _asr.transcribeFile(path, filename: 'voice.wav');
    if (!kIsWeb) {
      try {
        await deleteVoiceFile(path);
      } catch (_) {}
    }
    if (result.text != null) {
      _lastWords = result.text!;
      _errorMsg = '';
      return _lastWords;
    }
    _errorMsg = result.error;
    return null;
  }

  Future<CloudAsrResult> _uploadWebBlob(String path) async {
    try {
      final dio = withDomesticHeaders(Dio());
      final response = await dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes));
      final bytes = response.data ?? const <int>[];
      if (bytes.length < 500) return CloudAsrResult.fail('录音太短，请按住说话');
      return _asr.transcribeBytes(bytes, filename: 'voice.wav');
    } catch (_) {
      return CloudAsrResult.fail('录音上传失败，请改用文字输入');
    }
  }

  Future<void> stopListening() => cancel();

  @override
  Future<void> cancel() async {
    _isListening = false;
    if (_mode == _CaptureMode.native) await _native.cancel();
    if (_mode == _CaptureMode.webNative) await _web.cancel();
    if (_mode == _CaptureMode.record && _recorder != null && await _recorder!.isRecording()) {
      await _recorder!.stop();
    }
    if (_recordPath.isNotEmpty && !kIsWeb) {
      try {
        await deleteVoiceFile(_recordPath);
      } catch (_) {}
    }
    _mode = _CaptureMode.idle;
  }

  void reset() {
    _lastWords = '';
    _errorMsg = '';
  }

  @Deprecated('使用 startRecording + stopAndRecognize')
  Future<bool> startListening({Function(String)? onResult}) => startRecording();
}

enum _CaptureMode { idle, native, webNative, record }
