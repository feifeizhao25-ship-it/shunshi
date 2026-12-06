/// 生产构建默认不打开的开关。值由主人用编译参数填，这里不定具体供应商或提交号。
class ReleaseSurface {
  /// 为 true 时关于页可以出现开发入口。默认关闭，正式包不显示。
  static const bool showDevSurfaces = bool.fromEnvironment('SHOW_DEV_SURFACES');

  /// 额外语音供应商。空字符串表示只用系统语音和现有国产识别，不接国际语音。
  static const String voiceProvider = String.fromEnvironment('VOICE_PROVIDER');

  /// 国际模型。空字符串表示关闭。
  static const String intlModelProvider = String.fromEnvironment('INTL_MODEL_PROVIDER');

  static bool get intlModelEnabled => intlModelProvider.trim().isNotEmpty;
  static bool get extraVoiceEnabled => voiceProvider.trim().isNotEmpty;
}
