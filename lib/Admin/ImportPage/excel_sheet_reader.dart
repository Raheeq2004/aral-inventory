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

/// One sheet of a file: its name + its plain rows (header first).
/// A "record" = a small bundle of named values, no class needed.
typedef SheetRows = ({String name, List<List<Object?>> rows});

class ExcelSheetReader {
  const ExcelSheetReader._();

  /// The FIRST sheet only (the items import uses this one).
  /// [bytes] = the whole file, as the file picker gives it.
  /// Throws a [FormatException] with a message the admin can read when the
  /// file is not a valid .xlsx (for example an old .xls file).
  static List<List<Object?>> read(Uint8List bytes) {
    final book = _open(bytes);

    // `tables` is a map: sheet name → sheet. We use the FIRST sheet.
    return _plainRows(book.tables.values.first);
  }

  /// EVERY sheet of the file (the shelves import uses this: the manager's
  /// file has one sheet per warehouse).
  static List<SheetRows> readSheets(Uint8List bytes) {
    final book = _open(bytes);
    return [
      for (final entry in book.tables.entries)
        (name: entry.key, rows: _plainRows(entry.value)),
    ];
  }

  /// Opens the file. Both functions above start here.
  static Excel _open(Uint8List bytes) {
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
    return book;
  }

  /// One sheet → a list of rows, each a list of plain cells.
  /// `cell?.value` → a cell can be null (never touched in Excel).
  static List<List<Object?>> _plainRows(Sheet sheet) => [
    for (final row in sheet.rows) [for (final cell in row) _plain(cell?.value)],
  ];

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