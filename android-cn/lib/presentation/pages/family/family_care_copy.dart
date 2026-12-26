/// 家人节气关怀展示前去掉重复前缀，避免出现「饮食：饮食：」或「作息：第1天作息：」。
String cleanFamilyCareLine(String raw) {
  var text = raw.trim();
  final prefixes = <String>['饮食：', '饮食:', '作息：', '作息:', '禁忌：', '禁忌:', '动作：', '动作:', '心情：', '心情:'];
  final dayRest = RegExp(r'^第\d+天作息[：:]');
  var changed = true;
  while (text.isNotEmpty && changed) {
    changed = false;
    for (final prefix in prefixes) {
      if (text.startsWith(prefix)) {
        text = text.substring(prefix.length).trimLeft();
        changed = true;
      }
    }
    final match = dayRest.firstMatch(text);
    if (match != null) {
      text = text.substring(match.end).trimLeft();
      changed = true;
    }
  }
  return text;
}

String displayFamilyCareLine(String label, String? raw) {
  final body = cleanFamilyCareLine(raw ?? '');
  if (body.isEmpty) return '';
  return '$label$body';
}
