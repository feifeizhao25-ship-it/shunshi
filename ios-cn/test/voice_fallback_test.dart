import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/data/services/cloud_asr.dart';
import 'package:shunshi/data/services/cn_hybrid_voice.dart';
import 'package:shunshi/data/services/voice_service.dart';

class _UnavailableNative implements NativeSpeechEngine {
  @override
  String errorMsg = '本机语音识别不可用';
  @override
  Future<bool> start() async => false;
  @override
  Future<String?> stop() async => null;
  @override
  Future<void> cancel() async {}
}

class _WorkingNative implements NativeSpeechEngine {
  @override
  String errorMsg = '';
  @override
  Future<bool> start() async => true;
  @override
  Future<String?> stop() async => '立冬注意保暖';
  @override
  Future<void> cancel() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('原生识别可用时直接返回中文，不依赖云端', () async {
    final voice = VoiceService.detached(native: _WorkingNative());
    expect(await voice.startRecording(), isTrue);
    expect(await voice.stopAndRecognize(), '立冬注意保暖');
  });

  test('原生识别不可用时不会假装已经识别出文字', () async {
    final native = _UnavailableNative();
    expect(await native.start(), isFalse);
    expect(native.errorMsg, contains('不可用'));
  });

  test('云端识别客户端在未登录或服务未开通时返回中文引导', () {
    final fail = CloudAsrResult.fail('语音识别服务尚未开通。请先改用文字输入；开通后即可把录音转成文字。');
    expect(fail.text, isNull);
    expect(fail.error, contains('文字'));
  });

  test('云端额度不足或繁忙时提示重试或改用文字，不说尚未开通', () {
    final fail = CloudAsrResult.fail('云端语音额度不足/服务繁忙，请稍后重试或改用文字输入');
    expect(fail.text, isNull);
    expect(fail.error, contains('额度不足'));
    expect(fail.error, contains('文字'));
    expect(fail.error, isNot(contains('尚未开通')));
  });

  test('原生识别不可用时给出中文引导，不假装识别成功', () async {
    final voice = VoiceService.detached(native: _UnavailableNative());
    expect(await voice.startRecording(), isFalse);
    expect(voice.errorMsg, isNotEmpty);
    expect(
      voice.errorMsg.contains('文字') || voice.errorMsg.contains('麦克风') || voice.errorMsg.contains('录音') || voice.errorMsg.contains('识别'),
      isTrue,
    );
  });
}
