import 'package:clinicops/logic/discrepancy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shortage', () {
    final r = calculateDiscrepancy(100, 90)!;
    expect(r.difference, -10);
    expect(r.status, DiscrepancyStatus.shortage);
  });
  test('excess', () {
    final r = calculateDiscrepancy(50, 55)!;
    expect(r.difference, 5);
    expect(r.status, DiscrepancyStatus.excess);
  });
  test('no discrepancy', () {
    final r = calculateDiscrepancy(20, 20)!;
    expect(r.difference, 0);
    expect(r.status, DiscrepancyStatus.none);
  });
  test('zero is valid', () => expect(calculateDiscrepancy(0, 0)!.status, DiscrepancyStatus.none));
  test('missing or invalid skips comparison', () {
    expect(calculateDiscrepancy(null, 5), isNull);
    expect(calculateDiscrepancy(5, null), isNull);
    expect(calculateDiscrepancy(-1, 5), isNull);
  });
  test('parseQuantity', () {
    expect(parseQuantity('12'), 12);
    expect(parseQuantity(' 0 '), 0);
    expect(parseQuantity(7.0), 7);
    for (final bad in ['', 'abc', '-3', '1.5', null, -2, 2.5]) {
      expect(parseQuantity(bad), isNull, reason: '$bad');
    }
  });
}
