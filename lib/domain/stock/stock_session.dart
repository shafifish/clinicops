/// Stock-count history model for FR4. Plain Dart, no Flutter.
library;

/// One line of a finished stock count, as shown when a session is opened
/// (FR4 acceptance criterion 2).
class StockSessionLine {
  const StockSessionLine({
    required this.medicineName,
    required this.expectedQuantity,
    required this.countedQuantity,
  });

  final String medicineName;
  final int expectedQuantity;
  final int countedQuantity;

  /// Counted minus expected. Negative means short, positive means over.
  int get difference => countedQuantity - expectedQuantity;

  bool get isDiscrepancy => difference != 0;

  /// Label rather than colour alone, per the SRS interface conventions.
  String get statusLabel => switch (difference) {
        0 => 'Match',
        < 0 => 'Short',
        _ => 'Over',
      };
}

/// One past stock-count session in the history list (FR4).
class StockSessionSummary {
  const StockSessionSummary({
    required this.id,
    required this.date,
    required this.recordedBy,
    required this.itemCount,
    required this.discrepancyCount,
  });

  final String id;

  /// When the session was counted.
  final DateTime date;

  /// The staff member who recorded it.
  final String recordedBy;
  final int itemCount;
  final int discrepancyCount;

  bool get hasDiscrepancies => discrepancyCount > 0;

  /// Short summary for the history row, for example "2 of 20 differ".
  String get discrepancySummary => hasDiscrepancies
      ? '$discrepancyCount of $itemCount differ'
      : 'All $itemCount match';
}

/// Sessions newest first (FR4 acceptance criterion 1).
///
/// Sorting lives here rather than in the query so it can be tested without
/// Firestore, and so the order is the same whatever the source.
List<StockSessionSummary> newestFirst(Iterable<StockSessionSummary> sessions) {
  final list = sessions.toList();
  list.sort((a, b) => b.date.compareTo(a.date));
  return list;
}

/// Builds the summary counts from the lines of one session.
StockSessionSummary summarise({
  required String id,
  required DateTime date,
  required String recordedBy,
  required List<StockSessionLine> lines,
}) {
  return StockSessionSummary(
    id: id,
    date: date,
    recordedBy: recordedBy,
    itemCount: lines.length,
    discrepancyCount: lines.where((l) => l.isDiscrepancy).length,
  );
}

/// The rows sent to the AI payload builder for a day's stock count.
///
/// The keys must stay exactly `AiPayloadBuilder.stockKeys`.
List<Map<String, Object?>> stockAiRows(Iterable<StockSessionLine> lines) {
  return [
    for (final l in lines)
      {
        'medicine': l.medicineName,
        'expected': l.expectedQuantity,
        'counted': l.countedQuantity,
        'difference': l.difference,
      },
  ];
}
