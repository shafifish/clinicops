import 'package:clinicops/domain/stock/latest_stock.dart';
import 'package:clinicops/domain/stock/stock_history_repository.dart';
import 'package:clinicops/domain/stock/stock_session.dart';
import 'package:clinicops/repositories/in_memory_stock_history_repository.dart';
import 'package:flutter_test/flutter_test.dart';

StockSessionSummary _session(String id, DateTime date) => StockSessionSummary(
  id: id,
  date: date,
  recordedBy: 'u1',
  itemCount: 1,
  discrepancyCount: 0,
);

StockSessionLine _line(String name, int expected, int counted) =>
    StockSessionLine(
      medicineName: name,
      expectedQuantity: expected,
      countedQuantity: counted,
    );

void main() {
  final today = DateTime(2026, 12, 24, 15, 0);

  test('returns the lines of the newest count done today', () async {
    final repo = InMemoryStockHistoryRepository(
      sessions: [
        _session('morning', DateTime(2026, 12, 24, 9, 0)),
        _session('afternoon', DateTime(2026, 12, 24, 14, 0)),
      ],
      lines: {
        'morning': [_line('ORS', 12, 12)],
        'afternoon': [_line('ORS', 12, 10)],
      },
    );

    final lines = await latestCountLinesOn(repo, today);

    expect(lines, hasLength(1));
    expect(lines.first.countedQuantity, 10);
    expect(repo.lineCalls, ['afternoon']);
  });

  test('ignores a count from an earlier day', () async {
    final repo = InMemoryStockHistoryRepository(
      sessions: [_session('old', DateTime(2026, 12, 23, 16, 0))],
      lines: {
        'old': [_line('Paracetamol 500mg', 50, 45)],
      },
    );

    final lines = await latestCountLinesOn(repo, today);

    expect(lines, isEmpty);
    expect(repo.lineCalls, isEmpty);
  });

  test('returns nothing when there are no finished counts', () async {
    final repo = InMemoryStockHistoryRepository();

    expect(await latestCountLinesOn(repo, today), isEmpty);
  });

  test('picks the count from today over older days', () async {
    final repo = InMemoryStockHistoryRepository(
      sessions: [
        _session('a', DateTime(2026, 12, 22, 9, 0)),
        _session('b', DateTime(2026, 12, 23, 9, 0)),
        _session('c', DateTime(2026, 12, 24, 8, 0)),
      ],
      lines: {
        'a': [_line('ORS', 12, 1)],
        'b': [_line('ORS', 12, 2)],
        'c': [_line('ORS', 12, 3)],
      },
    );

    final lines = await latestCountLinesOn(repo, today);

    expect(lines.single.countedQuantity, 3);
  });

  test('passes on a history error', () async {
    final repo = InMemoryStockHistoryRepository(
      sessions: [_session('a', DateTime(2026, 12, 24, 9, 0))],
    )..failNextWatch = true;

    expect(
      () => latestCountLinesOn(repo, today),
      throwsA(isA<StockHistoryException>()),
    );
  });

  test('passes on an error reading the lines', () async {
    final repo = InMemoryStockHistoryRepository(
      sessions: [_session('a', DateTime(2026, 12, 24, 9, 0))],
    )..failNextLines = true;

    expect(
      () => latestCountLinesOn(repo, today),
      throwsA(isA<StockHistoryException>()),
    );
  });
}
