
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';

import '../logic/expected_import.dart';

class ExpectedStockImportService {
  Future<({String fileName, ImportResult result})?>
      pickAndParseFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );

    // User cancelled file selection.
    if (file == null) {
      return null;
    }

    final bytes = await file.readAsBytes();

    if (bytes.isEmpty) {
      throw Exception('Unable to read the selected Excel file.');
    }

    final workbook = Excel.decodeBytes(bytes);

    if (workbook.tables.isEmpty) {
      throw Exception('The Excel file contains no worksheets.');
    }

    final sheetName = workbook.tables.keys.first;
    final sheet = workbook.tables[sheetName];

    if (sheet == null) {
      throw Exception('Unable to read the Excel worksheet.');
    }

    final rows = sheet.rows.map((row) {
      return row.map((cell) => cell?.value).toList();
    }).toList();

    final result = parseExpectedRows(rows);

    return (
      fileName: file.name,
      result: result,
    );
  }
}
