import 'dart:typed_data';

import 'package:aral_project/Admin/ImportPage/excel_sheet_reader.dart';
import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

// Builds a real .xlsx file in memory (no file on disk needed).
Uint8List _makeXlsx(List<List<CellValue>> rows) {
  final book = Excel.createExcel();
  final sheet = book['Sheet1'];
  for (final r in rows) {
    sheet.appendRow(r);
  }
  return Uint8List.fromList(book.encode()!);
}

void main() {
  test('reads text, whole numbers and decimals', () {
    final bytes = _makeXlsx([
      [TextCellValue('Item Code'), TextCellValue('Length')],
      [TextCellValue('2MFMF-BT140'), const DoubleCellValue(6.5)],
      [TextCellValue('A1'), const IntCellValue(6)],
    ]);
    final rows = ExcelSheetReader.read(bytes);
    expect(rows[0], ['Item Code', 'Length']);
    expect(rows[1], ['2MFMF-BT140', 6.5]);
    expect(rows[2][1], 6);
  });

  test('a file that is not an xlsx gives a clear FormatException', () {
    expect(
      () => ExcelSheetReader.read(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
  });

  test('Excel file → reader → checker works end to end', () {
    final bytes = _makeXlsx([
      [TextCellValue('Item Code'), TextCellValue('Length')],
      [TextCellValue('2mfmf-bt140'), const DoubleCellValue(6)],
      [TextCellValue('3RAL-SL220'), TextCellValue('')],
    ]);
    final result = ImportChecker.check(ExcelSheetReader.read(bytes), []);
    expect(result.newCount, 1);
    expect(result.errorCount, 1);
  });
}
