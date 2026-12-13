import 'dart:isolate';
import 'dart:typed_data';

import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/foundation.dart' show kIsWeb;

// ─────────────────────────────────────────────────────────────────────────
// STEP 5b: the Excel files the Import page can create.
//   • template()     → an EMPTY sheet with the right column names, so the
//                      admin's file always matches the database.
//   • codesSheet()   → the labelled items with their ITM codes.
//   • skippedRows()  → the rows that were NOT added, with the reason.
// `as xl` = every class of the package is written xl.Something (the package
// has its own TextSpan class that clashes with Flutter's, see the reader).
// ─────────────────────────────────────────────────────────────────────────
class ImportFiles {
  const ImportFiles._();

  /// Same names the checker looks for.
  static const List<String> templateColumns = [
    'Item Code',
    'Length',
    'COLOR',
    'UOM Code',
    'SW',
    'Stock',
  ];

  /// The empty template.
  static Uint8List template() => _build(
    'Items',
    templateColumns,
    const [],
    widths: [22, 10, 12, 12, 10, 10],
  );

  /// Same as [codesSheet], but built on ANOTHER thread (an isolate), so the
  /// screen does not freeze with thousands of labels.
  ///
  /// WHY it lives here and not inside the page: this is a STATIC method, so
  /// the function we send to the other thread cannot carry the page (State),
  /// the BuildContext or the async machinery with it. Inside a page method
  /// Dart tried to copy all of that and failed with "object is unsendable".
  /// kIsWeb: a browser has no isolates, so there we work on this thread.
  static Future<Uint8List> codesSheetOffThread(List<LabelItem> items) {
    if (kIsWeb) return Future.value(codesSheet(items));
    return Isolate.run(() => codesSheet(items));
  }

  /// id · Item Code · Length · COLOR · QR text ("ITM-1201").
  static Uint8List codesSheet(List<LabelItem> items) {
    return _build(
      'Items',
      const ['id', 'Item Code', 'Length', 'COLOR', 'QR text'],
      [
        for (final i in items)
          [
            xl.IntCellValue(i.id),
            xl.TextCellValue(i.code),
            xl.DoubleCellValue(i.length),
            xl.TextCellValue(i.color),
            xl.TextCellValue(i.qrText),
          ],
      ],
      widths: [8, 22, 10, 12, 14],
    );
  }

  /// The rows that were NOT added (Exists + Error), with the reason.
  /// The 6 original columns come FIRST, so the admin can fix the rows and
  /// upload this same file again (extra columns are ignored by the checker).
  static Uint8List skippedRows(List<ImportRow> rows) {
    // Keeps numbers as numbers and everything else as text. We accept any
    // type (Object?) because a row may hold null or a parsed number.
    xl.CellValue cell(Object? v) => switch (v) {
      null => xl.TextCellValue(''),
      final int n => xl.IntCellValue(n),
      final double d => xl.DoubleCellValue(d),
      _ => xl.TextCellValue(v.toString()),
    };

    return _build(
      'Skipped rows',
      const [
        'Item Code',
        'Length',
        'COLOR',
        'UOM Code',
        'SW',
        'Stock',
        'Status',
        'Reason',
        'Row in your file',
      ],
      [
        for (final r in rows)
          [
            cell(r.code),
            cell(r.length),
            cell(r.color),
            cell(r.uom),
            cell(r.sw),
            cell(r.stock),
            xl.TextCellValue(
              r.status == ImportRowStatus.error ? 'Error' : 'Exists',
            ),
            cell(r.message),
            cell(r.rowNumber),
          ],
      ],
      widths: [22, 10, 12, 12, 10, 10, 10, 48, 16],
    );
  }

  static Uint8List _build(
    String sheetName,
    List<String> headers,
    List<List<xl.CellValue>> rows, {
    required List<double> widths,
  }) {
    final book = xl.Excel.createExcel();
    book.rename('Sheet1', sheetName);
    final sheet = book[sheetName];

    // Navy header with white bold text (the same style as the Reports file).
    final headerStyle = xl.CellStyle(
      bold: true,
      fontColorHex: xl.ExcelColor.white,
      backgroundColorHex: xl.ExcelColor.fromHexString('#1F3A5F'),
    );
    for (var c = 0; c < headers.length; c++) {
      final cell = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0),
      );
      cell.value = xl.TextCellValue(headers[c]);
      cell.cellStyle = headerStyle;
      sheet.setColumnWidth(c, widths[c]);
    }
    for (final row in rows) {
      sheet.appendRow(row);
    }

    final bytes = book.encode();
    if (bytes == null) throw Exception('Could not create the Excel file');
    return Uint8List.fromList(bytes);
  }
}
