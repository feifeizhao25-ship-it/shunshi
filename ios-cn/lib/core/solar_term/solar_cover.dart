/// 节气封面插画资源映射（assets/images/solar/<pinyin>.webp）。
const Map<String, String> _solarCoverPinyin = {
  '立春': 'lichun', '雨水': 'yushui', '惊蛰': 'jingzhe', '春分': 'chunfen', '清明': 'qingming', '谷雨': 'guyu',
  '立夏': 'lixia', '小满': 'xiaoman', '芒种': 'mangzhong', '夏至': 'xiazhi', '小暑': 'xiaoshu', '大暑': 'dashu',
  '立秋': 'liqiu', '处暑': 'chushu', '白露': 'bailu', '秋分': 'qiufen', '寒露': 'hanlu', '霜降': 'shuangjiang',
  '立冬': 'lidong', '小雪': 'xiaoxue', '大雪': 'daxue', '冬至': 'dongzhi', '小寒': 'xiaohan', '大寒': 'dahan',
};

/// 返回节气封面资源路径；未知节气时返回 [fallback]。
String solarCoverAsset(String? termName, {String fallback = 'assets/images/solar/lichun.webp'}) {
  final known = solarCoverAssetIfKnown(termName);
  return known ?? fallback;
}

/// 已知节气的封面；未知或空名返回 null，避免悄悄落到立春。
String? solarCoverAssetIfKnown(String? termName) {
  final p = termName == null ? null : _solarCoverPinyin[termName.trim()];
  return p == null ? null : 'assets/images/solar/$p.webp';
}

/// 封面和标题用哪个节气名。
///
/// 指定了节气就用指定名。接口已经确认时用接口名（空则走空状态）。
/// 请求失败，或缓存里的节气和本地天文表不一致且尚未被本次接口确认时，用本地节气表，
/// 这样离线不会显示立春或上一节气的插图。
String solarIllustrationTerm({
  String? pinnedTerm,
  String? apiName,
  required bool confirmed,
  String? localName,
  required bool failed,
}) {
  final pinned = pinnedTerm?.trim() ?? '';
  if (pinned.isNotEmpty) return pinned;
  final api = apiName?.trim() ?? '';
  final local = localName?.trim() ?? '';
  if (confirmed) return api;
  if (failed && local.isNotEmpty) return local;
  if (api.isNotEmpty && local.isNotEmpty && api != local) return local;
  return api;
}
