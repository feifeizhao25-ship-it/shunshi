class ContentReport {
  ContentReport({required this.cardId, required this.reportedAt, required this.dueAt, required this.opened});

  final String cardId;
  final DateTime reportedAt;
  final DateTime dueAt;
  final bool opened;
}

ContentReport openContentReport(String cardId, DateTime reportedAt, Map<String, DateTime> openReports) {
  final card = cardId.trim();
  if (card.isEmpty) {
    throw ArgumentError('缺少卡片');
  }
  final moment = reportedAt.toUtc();
  final existing = openReports[card];
  if (existing != null) {
    return ContentReport(cardId: card, reportedAt: moment, dueAt: existing, opened: false);
  }
  final due = moment.add(const Duration(hours: 24));
  openReports[card] = due;
  return ContentReport(cardId: card, reportedAt: moment, dueAt: due, opened: true);
}

List<String> overdueContentReports(Map<String, DateTime> openReports, DateTime now) {
  final moment = now.toUtc();
  final cards = openReports.entries.where((entry) => !entry.value.isAfter(moment)).map((entry) => entry.key).toList();
  cards.sort();
  return cards;
}
