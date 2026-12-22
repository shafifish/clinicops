import '../domain/stock/stock_history_repository.dart';
import '../domain/stock/stock_session.dart';

/// Fake history for tests and demos. Same contract as the Firestore one.
class InMemoryStockHistoryRepository implements StockHistoryRepository {
  InMemoryStockHistoryRepository({
    List<StockSessionSummary> sessions = const [],
    Map<String, List<StockSessionLine>> lines = const {},
    this.fromCache = false,
  })  : _sessions = List.of(sessions),
        _lines = Map.of(lines);

  final List<StockSessionSummary> _sessions;
  final Map<String, List<StockSessionLine>> _lines;

  /// Lets a test drive the offline indicator without a real connection.
  final bool fromCache;

  /// Set to make the next call fail, so error states can be tested.
  bool failNextWatch = false;
  bool failNextLines = false;

  /// Session ids asked for, in order. Lets a test check what the screen read.
  final List<String> lineCalls = [];

  @override
  Stream<StockHistoryPage> watchSessions() {
    if (failNextWatch) {
      failNextWatch = false;
      return Stream.error(
        const StockHistoryException('Could not load stock-count history'),
      );
    }
    return Stream.value(
      StockHistoryPage(sessions: newestFirst(_sessions), fromCache: fromCache),
    );
  }

  @override
  Future<List<StockSessionLine>> linesFor(String sessionId) async {
    lineCalls.add(sessionId);
    if (failNextLines) {
      failNextLines = false;
      throw const StockHistoryException('Could not load this session');
    }
    return List.of(_lines[sessionId] ?? const []);
  }
}
