import 'package:aral_project/Admin/Models/item_row.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 1 of the Import page: the ROW CHECKER.
//
// Think of it as a teacher marking an exam: it gets the sheet the admin
// uploaded + the items already in Firebase, and marks every row:
//   newItem → will be added      exists → skipped      error → not added
//
// It is "pure": no Firebase, no screen, no phone. Same input → same output,
// so it can be tested in a second (see test/import_checker_test.dart).
// ─────────────────────────────────────────────────────────────────────────

/// What the check decided about ONE row.
/// `enum` = a fixed list of choices. Better than strings like "new"/"err":
/// a typo becomes a compile error instead of a silent bug.
enum ImportRowStatus { newItem, exists, error }

/// One checked row of the sheet.
class ImportRow {
  // `const` constructor: the object can never change after it is created.
  // Named parameters with defaults (`this.message = ''`) = optional ones.
  const ImportRow({
    required this.rowNumber,
    required this.status,
    this.message = '',
    this.code = '',
    this.length = 0,
    this.color = '',
    this.uom = '',
    this.sw = 0,
    this.stock = 0,
  });

  /// The row number as the admin sees it in Excel (the header is row 1,
  /// so the first item is row 2). Used in messages: "Row 7 · no length".
  final int rowNumber;
  final ImportRowStatus status;

  /// A short plain sentence for Exists / Error rows (empty for New).
  final String message;

  final String code; // always CAPITALS
  final double length; // metres
  final String color;
  final String uom;
  final double sw;
  final int stock;

  /// The map that is saved in Firebase for this item, using the SAME field
  /// names as the existing rows in `items`. [id] is the next free number.
  /// `Map<String, Object>` = text keys, values that are never null.
  Map<String, Object> toDbMap(int id) => {
    'id': id,
    'Item Code': code,
    'Length': length,
    'COLOR': color,
    'UOM Code': uom,
    'SW': sw,
    ItemRow.stockField: stock, // = 'Stock'
  };
}

/// The result of checking a whole file.
class ImportCheckResult {
  const ImportCheckResult({required this.rows, this.fileProblem});

  final List<ImportRow> rows;

  /// A problem with the WHOLE file (e.g. a required column is missing).
  /// null = the file itself is fine. `String?` = "a String or null".
  final String? fileProblem;

  // "Getters": values worked out from other fields, written like a field.
  int get newCount => _count(ImportRowStatus.newItem);
  int get existsCount => _count(ImportRowStatus.exists);
  int get errorCount => _count(ImportRowStatus.error);

  /// Only the rows that will be saved.
  List<ImportRow> get newRows =>
      rows.where((r) => r.status == ImportRowStatus.newItem).toList();

  /// The "Add N items" button is enabled only when this is true.
  bool get canImport => fileProblem == null && newCount > 0;

  int _count(ImportRowStatus s) => rows.where((r) => r.status == s).length;
}

class ImportChecker {
  // Private constructor: this class is only a place for functions,
  // nobody should create an object of it.
  const ImportChecker._();

  /// Columns the sheet MUST have (names as in the template).
  static const List<String> requiredColumns = ['Item Code', 'Length'];

  /// [sheet] = the sheet as plain values: sheet[0] is the header row, the
  /// others are items; each cell is a String, a number or null.
  /// [existing] = every item row that is already in Firebase.
  static ImportCheckResult check(
    List<List<Object?>> sheet,
    List<ItemRow> existing,
  ) {
    if (sheet.isEmpty) {
      return const ImportCheckResult(
        rows: [],
        fileProblem: 'The file is empty.',
      );
    }

    // 1) Find which column is which, by the NAME in the first row.
    //    Lower-case so "item code" and "Item Code" both work.
    //    `putIfAbsent`: if a name appears twice, the first column wins.
    final columns = <String, int>{};
    final header = sheet.first;
    for (var i = 0; i < header.length; i++) {
      final name = _text(header[i]).toLowerCase();
      if (name.isNotEmpty) columns.putIfAbsent(name, () => i);
    }

    // A "collection for": builds a list from a loop + an `if` in one go.
    final missing = [
      for (final c in requiredColumns)
        if (!columns.containsKey(c.toLowerCase())) c,
    ];
    if (missing.isNotEmpty) {
      return ImportCheckResult(
        rows: const [],
        fileProblem:
            'Column ${missing.join(' and ')} not found. '
            'Download the empty template and use its column names.',
      );
    }

    // Local helper function: the value of [column] in [row] (null if the
    // column doesn't exist or the row is shorter).
    Object? cell(List<Object?> row, String column) {
      final i = columns[column.toLowerCase()];
      if (i == null || i >= row.length) return null;
      return row[i];
    }

    // 2) Everything already in the database, as "CODE|length" keys.
    //    A `Set` = no duplicates + very fast `contains`.
    final inSystem = <String>{
      for (final item in existing) _key(item.code, item.length),
    };
    final seenInFile = <String>{}; // keys of the New rows of THIS file

    final rows = <ImportRow>[];

    for (var i = 1; i < sheet.length; i++) {
      final raw = sheet[i];

      // Completely empty line in Excel → ignore it quietly.
      if (raw.every((c) => _text(c).isEmpty)) continue;

      final rowNumber = i + 1; // header = row 1, first item = row 2

      // 3) Read and check the values. `problem` keeps the FIRST thing wrong.
      String? problem;
      final code = _text(cell(raw, 'Item Code')).toUpperCase();
      final lengthText = _text(cell(raw, 'Length'));
      var length = 0.0;

      if (code.isEmpty) {
        problem = 'No code. Fill in Item Code on this row.';
      } else if (lengthText.isEmpty) {
        problem = 'No length. Fill in Length (in metres).';
      } else {
        final l = _number(lengthText);
        if (l == null || l <= 0) {
          problem =
              '"$lengthText" is not a valid length. '
              'Use a number of metres, like 6 or 4.5.';
        } else {
          length = l;
        }
      }

      var sw = 0.0;
      final swText = _text(cell(raw, 'SW'));
      if (problem == null && swText.isNotEmpty) {
        final v = _number(swText);
        if (v == null || v < 0) {
          problem = 'SW must be a number (0 or more).';
        } else {
          sw = v;
        }
      }

      var stock = 0;
      final stockText = _text(cell(raw, 'Stock'));
      if (problem == null && stockText.isNotEmpty) {
        final v = _number(stockText);
        // `v != v.roundToDouble()` → it has decimals (e.g. 2.5): not whole
        if (v == null || v < 0 || v != v.roundToDouble()) {
          problem = 'Stock must be a whole number (0 or more).';
        } else {
          stock = v.toInt();
        }
      }

      final color = _text(cell(raw, 'COLOR'));
      final uom = _text(cell(raw, 'UOM Code'));

      // 4) Mark the row.
      if (problem != null) {
        rows.add(
          ImportRow(
            rowNumber: rowNumber,
            status: ImportRowStatus.error,
            message: problem,
            code: code,
            length: length,
            color: color,
          ),
        );
        continue; // go to the next row
      }

      final key = _key(code, length);
      final ImportRowStatus status;
      var message = '';
      if (inSystem.contains(key)) {
        status = ImportRowStatus.exists;
        message = 'Already in the system. It will be skipped.';
      } else if (!seenInFile.add(key)) {
        // `Set.add` returns false when the key was already there.
        status = ImportRowStatus.exists;
        message = 'Repeated in this file. Only the first one is added.';
      } else {
        status = ImportRowStatus.newItem;
      }

      rows.add(
        ImportRow(
          rowNumber: rowNumber,
          status: status,
          message: message,
          code: code,
          length: length,
          color: color,
          uom: uom,
          sw: sw,
          stock: stock,
        ),
      );
    }

    return ImportCheckResult(rows: rows);
  }

  /// The "same item" key, public so the Import provider can match a row of
  /// the sheet with the item that already exists in the database.
  static String keyOf(String code, double length) => _key(code, length);

  /// Same code + same length (to 1 mm) = the same item.
  /// `(length * 1000).round()` avoids tiny decimal differences:
  /// 6.0 and 6.0000001 become the same number.
  static String _key(String code, double length) =>
      '${code.trim().toUpperCase()}|${(length * 1000).round()}';

  /// Any cell value → trimmed text. Excel gives numbers as double
  /// (the code 9016 arrives as 9016.0), so a whole number is written
  /// without ".0".
  static String _text(Object? v) {
    if (v == null) return '';
    if (v is num && v.isFinite) {
      return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    }
    return v.toString().trim();
  }

  /// "6", "6.0", "6,5" (comma) and "6 m" all become a number.
  /// Returns null when the text is not a number.
  static double? _number(String text) {
    final cleaned = text
        .toLowerCase()
        .replaceAll('m', '')
        .replaceAll(',', '.')
        .replaceAll(' ', '');
    return double.tryParse(cleaned);
  }
}