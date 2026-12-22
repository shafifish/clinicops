import 'package:clinicops/domain/stock/stock_history_repository.dart';
import 'package:clinicops/domain/stock/stock_session.dart';
import 'package:clinicops/repositories/firestore_stock_history_repository.dart';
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
      final page = await repo.watchSessions().first;
      expect(page.sessions.map((x) => x.id), ['c', 'b', 'a']);
    });

    test('an empty history is empty, not an error', () async {
      final page = await InMemoryStockHistoryRepository().watchSessions().first;
      expect(page.isEmpty, isTrue);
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

  group('offline flag (FR4 offline exception)', () {
    test('server data is not flagged as cached', () async {
      final page =
          await InMemoryStockHistoryRepository(sessions: [s('a', 20)])
              .watchSessions()
              .first;
      expect(page.fromCache, isFalse);
    });

    test('cached data is flagged, and the sessions still come through',
        () async {
      final page = await InMemoryStockHistoryRepository(
        sessions: [s('a', 20)],
        fromCache: true,
      ).watchSessions().first;
      expect(page.fromCache, isTrue);
      expect(page.sessions, hasLength(1),
          reason: 'offline shows cached sessions, it does not hide them');
    });
  });

  group('Firestore field mapping', () {
    test('reads a finished session document', () {
      final out = stockSummaryFromMap('sess-1', {
        'createdBy': 'uid-siti',
        'status': 'finished',
        'sessionDate': DateTime(2026, 12, 20),
        'itemCount': 12,
        'discrepancyCount': 3,
      });
      expect(out.id, 'sess-1');
      expect(out.recordedBy, 'uid-siti');
      expect(out.date, DateTime(2026, 12, 20));
      expect(out.itemCount, 12);
      expect(out.discrepancyCount, 3);
      expect(out.discrepancySummary, '3 of 12 differ');
    });

    test('a document missing fields does not crash the list', () {
      final out = stockSummaryFromMap('sess-2', const {});
      expect(out.recordedBy, '');
      expect(out.itemCount, 0);
      expect(out.discrepancyCount, 0);
    });

    test('a pending server timestamp falls back instead of throwing', () {
      expect(stockDateFromValue(null), DateTime.fromMillisecondsSinceEpoch(0));
    });

    test('reads a count document', () {
      final line = stockLineFromMap(const {
        'medicineName': 'Loratadine 10mg',
        'expectedQuantity': 25,
        'countedQuantity': 23,
        'difference': -2,
        'status': 'short',
      });
      expect(line.medicineName, 'Loratadine 10mg');
      expect(line.difference, -2);
      expect(line.statusLabel, 'Short');
    });

    test('the difference is recomputed, not trusted from the document', () {
      final line = stockLineFromMap(const {
        'medicineName': 'Paracetamol',
        'expectedQuantity': 100,
        'countedQuantity': 90,
        'difference': 999,
      });
      expect(line.difference, -10,
          reason: 'C8: stock calculations use application logic');
    });
  });
}
