import 'package:clinicops/domain/stock/stock_history_repository.dart';
import 'package:clinicops/domain/stock/stock_session.dart';
import 'package:clinicops/repositories/in_memory_stock_history_repository.dart';
import 'package:flutter_test/flutter_test.dart';

StockSessionSummary s(String id, int day, {int diffs = 0}) =>
    StockSessionSummary(
      id: id,
      date: DateTime(2026, 12, day),
      recordedBy: 'uid-siti',
      itemCount: 10,
      discrepancyCount: diffs,
    );

void main() {
  group('filter (FR4)', () {
    final sessions = [s('a', 20), s('b', 21, diffs: 2), s('c', 22)];

    test('All keeps everything', () {
      expect(applyFilter(sessions, StockHistoryFilter.all), hasLength(3));
    });

    test('With discrepancies keeps only sessions that differ', () {
      final out = applyFilter(sessions, StockHistoryFilter.withDiscrepancies);
      expect(out.map((x) => x.id), ['b']);
    });

    test('labels match the chips on screen', () {
      expect(StockHistoryFilter.all.label, 'All');
      expect(StockHistoryFilter.withDiscrepancies.label, 'With discrepancies');
    });
  });

  group('staff label', () {
    test('the signed-in user sees You', () {
      expect(staffLabel('uid-siti', currentUid: 'uid-siti'), 'You');
    });

    test('someone else is shortened, never a raw uid', () {
      final label = staffLabel('abcdefghijklmnop', currentUid: 'uid-siti');
      expect(label, 'Staff abcdef');
      expect(label.length, lessThan(16));
    });

    test('a missing uid does not show as blank', () {
      expect(staffLabel('', currentUid: 'uid-siti'), 'Unknown');
    });
  });

  group('in-memory repository', () {
    test('returns sessions newest first', () async {
      final repo = InMemoryStockHistoryRepository(
        sessions: [s('a', 20), s('c', 22), s('b', 21)],
      );
      final out = await repo.watchSessions().first;
      expect(out.map((x) => x.id), ['c', 'b', 'a']);
    });

    test('an empty history returns an empty list, not an error', () async {
      final repo = InMemoryStockHistoryRepository();
      expect(await repo.watchSessions().first, isEmpty);
    });

    test('lines come back for the session asked for', () async {
      final repo = InMemoryStockHistoryRepository(
        sessions: [s('a', 20)],
        lines: {
          'a': const [
            StockSessionLine(
                medicineName: 'Paracetamol',
                expectedQuantity: 50,
                countedQuantity: 48),
          ],
        },
      );
      final lines = await repo.linesFor('a');
      expect(lines.single.statusLabel, 'Short');
      expect(repo.lineCalls, ['a']);
    });

    test('an unknown session gives no lines rather than throwing', () async {
      final repo = InMemoryStockHistoryRepository();
      expect(await repo.linesFor('nope'), isEmpty);
    });

    test('a failing load surfaces a StockHistoryException', () async {
      final repo = InMemoryStockHistoryRepository()..failNextLines = true;
      expect(
        () => repo.linesFor('a'),
        throwsA(isA<StockHistoryException>()),
      );
    });

    test('the watch error path surfaces too', () {
      final repo = InMemoryStockHistoryRepository()..failNextWatch = true;
      expect(repo.watchSessions(), emitsError(isA<StockHistoryException>()));
    });
  });
}
