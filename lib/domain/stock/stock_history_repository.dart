/// Reading saved stock-count sessions for FR4. Plain Dart, no Firebase.
///
/// The screens talk to this interface only, so the Firestore source can be
/// swapped for a fake in tests without touching the UI.
library;

import 'stock_session.dart';

class StockHistoryException implements Exception {
  const StockHistoryException(this.message);

  final String message;

  @override
  String toString() => 'StockHistoryException: $message';
}

abstract class StockHistoryRepository {
  /// Finished sessions, newest first (FR4 acceptance criterion 1).
  Stream<List<StockSessionSummary>> watchSessions();

  /// The counted lines of one session (FR4 acceptance criterion 2).
  Future<List<StockSessionLine>> linesFor(String sessionId);
}
