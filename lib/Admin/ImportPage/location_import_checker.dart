import 'package:aral_project/Admin/ImportPage/excel_sheet_reader.dart';
import 'package:aral_project/Admin/ImportPage/import_checker.dart'
    show ImportRowStatus;

// ─────────────────────────────────────────────────────────────────────────
// The ROW CHECKER for SHELVES (the twin of import_checker.dart, which checks
// ITEMS). It gets the sheets of the Excel file + the shelf codes that are
// already in Firebase, and marks every row:
//   newItem → will be added      exists → skipped      error → not added
//
// It is "pure": no Firebase, no screen. Same input → same output, so it can
// be tested in a second (see test/location_import_checker_test.dart).
//
// The manager's file has these columns (one sheet per warehouse):
//   Warehouse | Rack | Shelf No | Location Code
// We IGNORE the Location Code column: in his file it is an Excel formula,
// and we build the code ourselves, so it always has the right shape:
//   "WH1" + "A1" + "01"  →  "WH1-A1-01"
// ─────────────────────────────────────────────────────────────────────────

/// One checked row of the file.
class LocationRow {
  const LocationRow({
    required this.sheetName,
    required this.rowNumber,
    required this.status,
    this.message = '',
    this.warehouse = '',
    this.rack = '',
    this.shelf = '',
  });

  /// The sheet the row came from ("WH1 Locations"): the file can have
  /// several sheets, and row 5 alone would not say which one.
  final String sheetName;

  /// The row number as the admin sees it in Excel (the header is row 1).
  final int rowNumber;
  final ImportRowStatus status;

  /// A short plain sentence for Exists / Error rows (empty for New).
  final String message;

  final String warehouse; // "WH1"
  final String rack; // "A1"
  final String shelf; // "01" (always 2 digits)

  /// "WH1-A1-01": the text of the QR AND the `Location Code` in Firebase.
  String get code => '$warehouse-$rack-$shelf';

  /// The map that is saved in Firebase, with the SAME field names as the
  /// rows that are already in `locations`.
  Map<String, Object> toDbMap() => {
    'Location Code': code,
    'Warehouse': warehouse,
    'Rack': rack,
    'Shelf No': shelf,
  };
}

/// The result of checking a whole file.
class LocationCheckResult {
  const LocationCheckResult({required this.rows, this.fileProblem});

  final List<LocationRow> rows;

  /// A problem with the WHOLE file (a column is missing, the file is empty).
  /// null = the file itself is fine.
  final String? fileProblem;

  int get newCount => _count(ImportRowStatus.newItem);
  int get existsCount => _count(ImportRowStatus.exists);
  int get errorCount => _count(ImportRowStatus.error);

  /// Only the rows that will be saved (in the order of the file).
  List<LocationRow> get newRows =>
      rows.where((r) => r.status == ImportRowStatus.newItem).toList();

  /// Rows that are already in the system (the first one of each code).
  List<LocationRow> get existsRows =>
      rows.where((r) => r.status == ImportRowStatus.exists).toList();

  /// The rows that will NOT be saved (Exists + Error).
  List<LocationRow> get issueRows =>
      rows.where((r) => r.status != ImportRowStatus.newItem).toList();

  /// The "Add" button is enabled only when this is true.
  bool get canImport => fileProblem == null && newCount > 0;

  /// How many NEW shelves each warehouse gets: {WH1: 571, WH2: 360}.
  Map<String, int> get newByWarehouse {
    final map = <String, int>{};
    for (final r in newRows) {
      map[r.warehouse] = (map[r.warehouse] ?? 0) + 1;
    }
    return map;
  }

  int _count(ImportRowStatus s) => rows.where((r) => r.status == s).length;
}

class LocationImportChecker {
  const LocationImportChecker._();

  /// Columns every sheet MUST have (names as in the manager's file).
  static const List<String> requiredColumns = ['Warehouse', 'Rack', 'Shelf No'];

  // The shapes the stock keeper's scanner accepts (see
  // ScanFlowProvider.looksLikeLocation: WH1-A1-01). A shelf saved with
  // another shape could never be scanned, so we refuse it here.
  //   ^ = start, $ = end, \d = a digit, [A-Z] = one capital letter
  static final RegExp _warehouseShape = RegExp(r'^WH\d+$');
  static final RegExp _rackShape = RegExp(r'^[A-Z]\d+$');
  static final RegExp _shelfShape = RegExp(r'^\d{2}$');

  /// [sheets] = every sheet of the file (name + plain rows, header first).
  /// [existingCodes] = every Location Code already in Firebase (CAPITALS).
  static LocationCheckResult check(
    List<SheetRows> sheets,
    Set<String> existingCodes,
  ) {
    final rows = <LocationRow>[];
    final seenInFile = <String>{}; // codes of the New rows of THIS file
    var sheetsWithData = 0;

    for (final sheet in sheets) {
      // A completely empty sheet is ignored quietly.
      if (sheet.rows.isEmpty) continue;
      sheetsWithData++;

      // 1) Find which column is which, by the NAME in the first row.
      //    Lower-case so "shelf no" and "Shelf No" both work.
      final columns = <String, int>{};
      final header = sheet.rows.first;
      for (var i = 0; i < header.length; i++) {
        final name = _text(header[i]).toLowerCase();
        if (name.isNotEmpty) columns.putIfAbsent(name, () => i);
      }

      final missing = [
        for (final c in requiredColumns)
          if (!columns.containsKey(c.toLowerCase())) c,
      ];
      if (missing.isNotEmpty) {
        return LocationCheckResult(
          rows: const [],
          fileProblem:
              'Sheet "${sheet.name}": column ${missing.join(' and ')} '
              'not found. Use the columns Warehouse, Rack and Shelf No.',
        );
      }

      // The value of [column] in [row] (null if the row is shorter).
      Object? cell(List<Object?> row, String column) {
        final i = columns[column.toLowerCase()]!;
        return i < row.length ? row[i] : null;
      }

      for (var i = 1; i < sheet.rows.length; i++) {
        final raw = sheet.rows[i];
        final rowNumber = i + 1; // header = row 1, first shelf = row 2

        final warehouse = _text(cell(raw, 'Warehouse')).toUpperCase();
        final rack = _text(cell(raw, 'Rack')).toUpperCase();
        var shelf = _text(cell(raw, 'Shelf No')).toUpperCase();

        // A line with nothing in our 3 columns → ignore it quietly.
        if (warehouse.isEmpty && rack.isEmpty && shelf.isEmpty) continue;

        // Excel may give the shelf as a number: 7 → "07" (always 2 digits).
        if (int.tryParse(shelf) != null) shelf = shelf.padLeft(2, '0');

        // 2) Read and check the values. `problem` keeps the FIRST thing wrong.
        String? problem;
        if (warehouse.isEmpty) {
          problem = 'No warehouse. Fill in Warehouse on this row.';
        } else if (rack.isEmpty) {
          problem = 'No rack. Fill in Rack on this row.';
        } else if (shelf.isEmpty) {
          problem = 'No shelf. Fill in Shelf No on this row.';
        } else if (!_warehouseShape.hasMatch(warehouse)) {
          problem = '"$warehouse" is not a warehouse. Use WH1, WH2...';
        } else if (!_rackShape.hasMatch(rack)) {
          problem = '"$rack" is not a rack. Use a letter and a number, like A1.';
        } else if (!_shelfShape.hasMatch(shelf)) {
          problem = '"$shelf" is not a shelf. Use 2 digits, like 01.';
        }

        if (problem != null) {
          rows.add(
            LocationRow(
              sheetName: sheet.name,
              rowNumber: rowNumber,
              status: ImportRowStatus.error,
              message: problem,
              warehouse: warehouse,
              rack: rack,
              shelf: shelf,
            ),
          );
          continue; // go to the next row
        }

        // 3) Mark the row.
        final code = '$warehouse-$rack-$shelf';
        final ImportRowStatus status;
        var message = '';
        if (existingCodes.contains(code)) {
          status = ImportRowStatus.exists;
          message = 'Already in the system. It will be skipped.';
        } else if (!seenInFile.add(code)) {
          // `Set.add` returns false when the code was already there.
          status = ImportRowStatus.exists;
          message = 'Repeated in this file. Only the first one is added.';
        } else {
          status = ImportRowStatus.newItem;
        }

        rows.add(
          LocationRow(
            sheetName: sheet.name,
            rowNumber: rowNumber,
            status: status,
            message: message,
            warehouse: warehouse,
            rack: rack,
            shelf: shelf,
          ),
        );
      }
    }

    if (sheetsWithData == 0) {
      return const LocationCheckResult(
        rows: [],
        fileProblem: 'The file is empty.',
      );
    }
    return LocationCheckResult(rows: rows);
  }

  /// A cell → clean text. A whole number that Excel gives as 7.0 becomes
  /// "7" (not "7.0"). Spaces around the text are removed.
  static String _text(Object? v) {
    if (v == null) return '';
    if (v is double && v == v.roundToDouble()) return v.toInt().toString();
    return v.toString().trim();
  }
}