import 'discrepancy.dart';

class ImportRow {
  final String medicineName;
  final int quantity;
  const ImportRow(this.medicineName, this.quantity);
}

class ImportResult {
  final List<ImportRow> rows;
  final List<String> errors;
  const ImportResult(this.rows, this.errors);
  bool get ok => errors.isEmpty && rows.isNotEmpty;
}

const maxImportRows = 500;

/// Document id for a medicine: lower-case letters/digits, rest becomes "_".
String medicineSlug(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');

/// Row 1 = header. Column A = medicine, column B = expected quantity.
/// The whole file is rejected if any row is invalid.
ImportResult parseExpectedRows(List<List<Object?>> sheet) {
  final rows = <ImportRow>[];
  final errors = <String>[];
  for (var i = 1; i < sheet.length; i++) {
    final r = sheet[i];
    final name = (r.isNotEmpty ? r[0]?.toString() ?? '' : '').trim();
    final rawQty = r.length > 1 ? r[1] : null;
    if (name.isEmpty && (rawQty == null || rawQty.toString().trim().isEmpty)) continue;
    if (name.isEmpty || medicineSlug(name).isEmpty) {
      errors.add('Row ${i + 1}: medicine name is missing or invalid');
      continue;
    }
    final q = parseQuantity(rawQty);
    if (q == null) {
      errors.add('Row ${i + 1}: quantity must be a whole number, 0 or more');
      continue;
    }
    rows.add(ImportRow(name, q));
  }
  if (rows.isEmpty && errors.isEmpty) errors.add('No data rows found');
  if (rows.length > maxImportRows) errors.add('Too many rows (max $maxImportRows)');
  return ImportResult(rows, errors);
}
