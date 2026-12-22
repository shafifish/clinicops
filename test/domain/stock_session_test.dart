import 'package:clinicops/domain/ai/ai_payload_builder.dart';
import 'package:clinicops/domain/stock/stock_session.dart';
import 'package:flutter_test/flutter_test.dart';

StockSessionSummary session(String id, DateTime date,
        {int items = 10, int diffs = 0}) =>
    StockSessionSummary(
      id: id,
      date: date,
      recordedBy: 'Siti',
      itemCount: items,
      discrepancyCount: diffs,
    );

void main() {
  group('lines', () {
    test('difference is counted minus expected', () {
      const short = StockSessionLine(
          medicineName: 'Paracetamol', expectedQuantity: 50, countedQuantity: 48);
      expect(short.difference, -2);
      expect(short.isDiscrepancy, isTrue);
      expect(short.statusLabel, 'Short');
    });

    test('an exact count matches', () {
      const ok = StockSessionLine(
          medicineName: 'Loratadine', expectedQuantity: 20, countedQuantity: 20);
      expect(ok.difference, 0);
      expect(ok.isDiscrepancy, isFalse);
      expect(ok.statusLabel, 'Match');
    });

    test('counting more than expected is over', () {
      const over = StockSessionLine(
          medicineName: 'Cetirizine', expectedQuantity: 30, countedQuantity: 35);
      expect(over.difference, 5);
      expect(over.statusLabel, 'Over');
    });
  });

  group('history order (FR4 criterion 1)', () {
    test('newest first', () {
      final list = newestFirst([
        session('a', DateTime(2026, 12, 20)),
        session('c', DateTime(2026, 12, 23)),
        session('b', DateTime(2026, 12, 21)),
      ]);
      expect(list.map((s) => s.id), ['c', 'b', 'a']);
    });

    test('an empty history stays empty (FR4 criterion 3)', () {
      expect(newestFirst([]), isEmpty);
    });

    test('does not change the list it was given', () {
      final original = [
        session('a', DateTime(2026, 12, 20)),
        session('b', DateTime(2026, 12, 23)),
      ];
      newestFirst(original);
      expect(original.first.id, 'a');
    });
  });

  group('summary', () {
    test('counts the lines that differ', () {
      final s = summarise(
        id: 's1',
        date: DateTime(2026, 12, 23),
        recordedBy: 'Siti',
        lines: const [
          StockSessionLine(
              medicineName: 'A', expectedQuantity: 10, countedQuantity: 10),
          StockSessionLine(
              medicineName: 'B', expectedQuantity: 10, countedQuantity: 8),
          StockSessionLine(
              medicineName: 'C', expectedQuantity: 5, countedQuantity: 7),
        ],
      );
      expect(s.itemCount, 3);
      expect(s.discrepancyCount, 2);
      expect(s.hasDiscrepancies, isTrue);
      expect(s.discrepancySummary, '2 of 3 differ');
    });

    test('reads well when everything matches', () {
      expect(session('s', DateTime(2026, 12, 23), items: 20).discrepancySummary,
          'All 20 match');
    });
  });

  group('AI rows', () {
    test('only use keys the payload builder allows', () {
      final rows = stockAiRows(const [
        StockSessionLine(
            medicineName: 'Paracetamol', expectedQuantity: 50, countedQuantity: 48),
      ]);
      expect(rows.single.keys.every(AiPayloadBuilder.stockKeys.contains), isTrue);
    });
  });
}
