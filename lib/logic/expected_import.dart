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

/// Document ID for a medicine.
/// Lowercase letters and digits are retained; other characters become "_".
String medicineSlug(String name) {
  return name
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}

/// Row 1 = header.
/// Column A = medicine name.
/// Column B = expected quantity.
///
/// The whole file is rejected if any row is invalid or has a duplicate slug.
ImportResult parseExpectedRows(List<List<Object?>> sheet) {
  final rows = <ImportRow>[];
  final errors = <String>[];

  // Store the first Excel row number for each medicine document ID.
  final seenSlugs = <String, int>{};

  for (var i = 1; i < sheet.length; i++) {
    final rowNumber = i + 1;
    final row = sheet[i];

    final rawName = row.isNotEmpty ? row[0] : null;
    final rawQuantity = row.length > 1 ? row[1] : null;

    final nameIsBlank =
        rawName == null || (rawName is String && rawName.trim().isEmpty);

    final quantityIsBlank =
        rawQuantity == null ||
        (rawQuantity is String && rawQuantity.trim().isEmpty);

    // Ignore completely empty rows.
    if (nameIsBlank && quantityIsBlank) {
      continue;
    }

    // Medicine names must be text.
    if (rawName is! String) {
      errors.add('Row $rowNumber: medicine name must be text.');
      continue;
    }

    final name = rawName.trim();
    final slug = medicineSlug(name);

    if (name.isEmpty || slug.isEmpty) {
      errors.add('Row $rowNumber: medicine name is missing or invalid.');
      continue;
    }

    // Reject identical names and different names that generate
    // the same Firestore document ID.
    if (seenSlugs.containsKey(slug)) {
      final firstRow = seenSlugs[slug]!;

      errors.add(
        'Row $rowNumber: "$name" is a duplicate stock item. '
        'It conflicts with row $firstRow.',
      );
      continue;
    }

    seenSlugs[slug] = rowNumber;

    final quantity = parseQuantity(rawQuantity);

    if (quantity == null) {
      errors.add('Row $rowNumber: quantity must be a whole number, 0 or more.');
      continue;
    }

    rows.add(ImportRow(name, quantity));
  }

  if (rows.isEmpty && errors.isEmpty) {
    errors.add('No data rows found.');
  }

  if (rows.length > maxImportRows) {
    errors.add('Too many rows (maximum $maxImportRows).');
  }

  return ImportResult(rows, errors);
}
