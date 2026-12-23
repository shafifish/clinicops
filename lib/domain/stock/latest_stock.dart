/// Which saved stock count the AI may summarise (FR11, FR12). Plain Dart.
///
/// The AI daily report and the AI handover used to read demo data. They now
/// read the real counts staff finished in the Stock screen (FR1 to FR3).
library;

import 'stock_history_repository.dart';
import 'stock_session.dart';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The lines of the newest finished stock count done on [day].
///
/// Returns an empty list when no count was finished that day, so a report is
/// never built from an older day's numbers. Throws [StockHistoryException]
/// if the history cannot be read.
Future<List<StockSessionLine>> latestCountLinesOn(
  StockHistoryRepository repository,
  DateTime day,
) async {
  final page = await repository.watchSessions().first;
  for (final session in newestFirst(page.sessions)) {
    if (_sameDay(session.date, day)) {
      return repository.linesFor(session.id);
    }
  }
  return const [];
}
