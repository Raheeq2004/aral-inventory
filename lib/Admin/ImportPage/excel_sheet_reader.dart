import 'dart:typed_data';

import 'package:excel/excel.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 2a of the Import page: read the .xlsx file into PLAIN rows.
//
// The `excel` package gives every cell as a special CellValue object
// (TextCellValue, IntCellValue, ...). The checker should not need to know
// about that package, so this file turns each cell into a plain Dart
// value: a String, a number, or null (empty cell).
//   [['Item Code','Length'], ['2MFMF-BT140', 6.5], ...]
// ─────────────────────────────────────────────────────────────────────────
class ExcelSheetReader {
  const ExcelSheetReader._();

  /// [bytes] = the whole file, as the file picker gives it.
  /// Throws a [FormatException] with a message the admin can read when the
  /// file is not a valid .xlsx (for example an old .xls file).
  static List<List<Object?>> read(Uint8List bytes) {
    final Excel book;
    try {
      book = Excel.decodeBytes(bytes);
    } catch (_) {
      // `catch (_)` = "any error, I don't need its details".
      throw const FormatException(
        'This file could not be read. Save it as an Excel .xlsx file and try again.',
      );
    }

    if (book.tables.isEmpty) {
      throw const FormatException('The file has no sheets.');
    }

    // `tables` is a map: sheet name → sheet. We use the FIRST sheet.
    final sheet = book.tables.values.first;

    // Nested "collection for": for every row, a list of its plain cells.
    // `cell?.value` → a cell can be null (never touched in Excel).
    return [
      for (final row in sheet.rows)
        [for (final cell in row) _plain(cell?.value)],
    ];
  }

  /// One CellValue → String / number / null.
  static Object? _plain(CellValue? v) {
    if (v == null) return null;
    // `is` checks the type AND lets us use the type's own fields after it.
    if (v is IntCellValue) return v.value;
    if (v is DoubleCellValue) return v.value;
    if (v is TextCellValue) {
      // The package keeps text as its own rich-text object (it can hold
      // bold/colour parts). `toString()` joins all its parts into the plain
      // text we need.
      return v.value.toString();
    }
    // Anything else (a formula, a date, TRUE/FALSE): use its text form.
    // The checker will then show a clear message if it is not usable.
    return v.toString();
  }
}
