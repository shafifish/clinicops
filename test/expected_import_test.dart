import 'package:clinicops/logic/expected_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const header = ['Medicine', 'Expected Quantity'];
  test('valid file', () {
    final r = parseExpectedRows([header, ['Paracetamol 500mg', 100], ['Amoxicillin', '40.0'.split('.').first]]);
    expect(r.ok, isTrue);
    expect(r.rows.length, 2);
    expect(r.rows.first.quantity, 100);
  });
  test('blank rows are skipped', () {
    expect(parseExpectedRows([header, [null, null], ['A', 1]]).rows.length, 1);
  });
  test('invalid quantity rejects the file', () {
    final r = parseExpectedRows([header, ['A', 1], ['B', -5], ['C', 'x']]);
    expect(r.ok, isFalse);
    expect(r.errors.length, 2);
  });
  test('missing name rejected', () => expect(parseExpectedRows([header, [null, 5]]).ok, isFalse));
  test('empty file rejected', () => expect(parseExpectedRows([header]).ok, isFalse));
  test('slug', () => expect(medicineSlug(' Paracetamol 500mg! '), 'paracetamol_500mg'));
}
