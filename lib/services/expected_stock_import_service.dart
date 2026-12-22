import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';

import '../logic/expected_import.dart';

class ExpectedStockImportService {
  Future<({String fileName, ImportResult result})?> pickAndParseFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );

    // User cancelled file selection.
    if (file == null) {
      return null;
    }

    final bytes = await file.readAsBytes();

    return parseBytes(bytes, file.name);
  }

  /// Parses actual XLSX bytes into the application's import rows.
  ///
  /// This method is also used by tests to verify Excel cell conversion.
  ({String fileName, ImportResult result}) parseBytes(
    List<int> bytes,
    String fileName,
  ) {
    if (bytes.isEmpty) {
      throw FormatException('Unable to read the selected Excel file.');
    }

    final workbook = Excel.decodeBytes(bytes);

    if (workbook.tables.isEmpty) {
      throw FormatException('The Excel file contains no worksheets.');
    }

    final sheetName = workbook.tables.keys.first;
    final sheet = workbook.tables[sheetName];

    if (sheet == null) {
      throw FormatException('Unable to read the Excel worksheet.');
    }

    final rows = sheet.rows.map((row) {
      return row.map((cell) {
        return _convertCellValue(cell?.value);
      }).toList();
    }).toList();

    final result = parseExpectedRows(rows);

    return (fileName: fileName, result: result);
  }

  /// Converts Excel 4.x typed cell values into ordinary Dart values.
  ///
  /// IntCellValue    -> int
  /// DoubleCellValue -> double
  /// TextCellValue   -> String
  ///
  /// Unsupported values remain typed objects so that the parser rejects
  /// them instead of accidentally treating them as valid data.
  Object? _convertCellValue(CellValue? cell) {
    if (cell == null) {
      return null;
    }

    if (cell is IntCellValue) {
      return cell.value;
    }

    if (cell is DoubleCellValue) {
      return cell.value;
    }

    if (cell is TextCellValue) {
      return _flattenTextSpan(cell.value);
    }

    return cell;
  }

  /// Extracts text from normal and rich-text Excel cells.
  String _flattenTextSpan(TextSpan span) {
    final buffer = StringBuffer();

    if (span.text != null) {
      buffer.write(span.text);
    }

    for (final child in span.children ?? const <TextSpan>[]) {
      buffer.write(_flattenTextSpan(child));
    }

    return buffer.toString();
  }
}
