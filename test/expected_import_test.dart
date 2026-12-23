import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clinicops/logic/expected_import.dart';
import 'package:clinicops/services/expected_stock_import_service.dart';

void main() {
  const header = ['Medicine', 'Expected Quantity'];

  group('parseExpectedRows', () {
    test('accepts valid medicine rows', () {
      final result = parseExpectedRows([
        header,
        ['Paracetamol 500mg', 100],
        ['Amoxicillin', '40'],
      ]);

      expect(result.ok, isTrue);
      expect(result.rows.length, 2);
      expect(result.rows[0].medicineName, 'Paracetamol 500mg');
      expect(result.rows[0].quantity, 100);
      expect(result.rows[1].quantity, 40);
    });

    test('skips completely blank rows', () {
      final result = parseExpectedRows([
        header,
        [null, null],
        ['A', 1],
        ['', ''],
      ]);

      expect(result.ok, isTrue);
      expect(result.rows.length, 1);
    });

    test('rejects negative and invalid quantities', () {
      final result = parseExpectedRows([
        header,
        ['A', 1],
        ['B', -5],
        ['C', 'invalid'],
      ]);

      expect(result.ok, isFalse);
      expect(result.errors.length, 2);
    });

    test('rejects fractional quantities', () {
      final result = parseExpectedRows([
        header,
        ['Paracetamol', 2.5],
      ]);

      expect(result.ok, isFalse);
      expect(result.errors, isNotEmpty);
    });

    test('rejects missing medicine names', () {
      final result = parseExpectedRows([
        header,
        [null, 5],
      ]);

      expect(result.ok, isFalse);
    });

    test('rejects non-text medicine names', () {
      final result = parseExpectedRows([
        header,
        [123, 5],
      ]);

      expect(result.ok, isFalse);
      expect(result.errors.single, contains('must be text'));
    });

    test('rejects an empty file', () {
      final result = parseExpectedRows([header]);

      expect(result.ok, isFalse);
    });

    test('generates the expected medicine slug', () {
      expect(medicineSlug(' Paracetamol 500mg! '), 'paracetamol_500mg');
    });

    test('rejects duplicate medicine names', () {
      final result = parseExpectedRows([
        header,
        ['Paracetamol', 50],
        ['Paracetamol', 80],
      ]);

      expect(result.ok, isFalse);
      expect(result.errors, isNotEmpty);
      expect(result.errors.first, contains('duplicate'));
    });

    test('rejects different names that produce the same slug', () {
      final result = parseExpectedRows([
        header,
        ['Paracetamol 500mg', 50],
        ['Paracetamol-500mg', 80],
      ]);

      expect(result.ok, isFalse);
      expect(result.errors, isNotEmpty);
      expect(result.errors.first, contains('duplicate'));
    });

    test('does not reject different medicine slugs', () {
      final result = parseExpectedRows([
        header,
        ['Paracetamol 500mg', 50],
        ['Amoxicillin 250mg', 80],
      ]);

      expect(result.ok, isTrue);
      expect(result.rows.length, 2);
    });
  });

  group('ExpectedStockImportService Excel conversion', () {
    test('parses actual XLSX bytes with different cell types', () {
      final workbook = Excel.createExcel();
      final sheet = workbook['Sheet1'];

      // Header row.
      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'Medicine',
      );
      sheet.cell(CellIndex.indexByString('B1')).value = TextCellValue(
        'Expected Quantity',
      );

      // Integer quantity.
      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Paracetamol 500mg',
      );
      sheet.cell(CellIndex.indexByString('B2')).value = IntCellValue(100);

      // Whole-number double quantity.
      sheet.cell(CellIndex.indexByString('A3')).value = TextCellValue(
        'Amoxicillin',
      );
      sheet.cell(CellIndex.indexByString('B3')).value = DoubleCellValue(40.0);

      // Text quantity.
      sheet.cell(CellIndex.indexByString('A4')).value = TextCellValue('ORS');
      sheet.cell(CellIndex.indexByString('B4')).value = TextCellValue('12');

      final bytes = workbook.save();

      expect(bytes, isNotNull);

      final service = ExpectedStockImportService();

      final parsed = service.parseBytes(bytes!, 'test_stock.xlsx');

      expect(parsed.fileName, 'test_stock.xlsx');
      expect(parsed.result.ok, isTrue);
      expect(parsed.result.rows.length, 3);

      expect(parsed.result.rows[0].quantity, 100);
      expect(parsed.result.rows[1].quantity, 40);
      expect(parsed.result.rows[2].quantity, 12);
    });

    test('rejects fractional quantity from an Excel double cell', () {
      final workbook = Excel.createExcel();
      final sheet = workbook['Sheet1'];

      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(
        'Medicine',
      );
      sheet.cell(CellIndex.indexByString('B1')).value = TextCellValue(
        'Expected Quantity',
      );

      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Paracetamol',
      );
      sheet.cell(CellIndex.indexByString('B2')).value = DoubleCellValue(2.5);

      final bytes = workbook.save()!;

      final result = ExpectedStockImportService()
          .parseBytes(bytes, 'invalid_stock.xlsx')
          .result;

      expect(result.ok, isFalse);
      expect(result.errors, isNotEmpty);
    });
  });
}
