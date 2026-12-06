/// 资料上的五个时间。缺了就写「未记录」，不编日期。
/// 失效日已过时标成「已失效」，页面不再把它当成仍在生效的建议。
String contentReviewLine(String raw, String Function(String) format) {
  if (raw.trim().isEmpty) return '未记录';
  return format(raw);
}

String contentExpiryLine(String raw, String Function(String) format, {DateTime? now}) {
  if (raw.trim().isEmpty) return '未记录';
  final parsed = DateTime.tryParse(raw);
  final clock = now ?? DateTime.now();
  if (parsed != null && !parsed.isAfter(clock)) return '已失效 ${format(raw)}';
  return format(raw);
}
