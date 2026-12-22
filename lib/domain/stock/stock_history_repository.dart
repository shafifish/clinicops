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

/// Sessions plus where they came from.
///
/// FR4's offline exception says cached sessions stay viewable with an
/// indicator, so the screen has to know the difference between data from the
/// server and data served from the on-device cache.
class StockHistoryPage {
  const StockHistoryPage({required this.sessions, this.fromCache = false});

  final List<StockSessionSummary> sessions;

  /// True when Firestore answered from its local cache rather than the
  /// server, which is what happens with no connection.
  final bool fromCache;

  bool get isEmpty => sessions.isEmpty;
}

abstract class StockHistoryRepository {
  /// Finished sessions, newest first (FR4 acceptance criterion 1).
  Stream<StockHistoryPage> watchSessions();

  /// The counted lines of one session (FR4 acceptance criterion 2).
  Future<List<StockSessionLine>> linesFor(String sessionId);
}
