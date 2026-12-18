import 'dart:async';
import 'dart:isolate';

import 'package:aral_project/Admin/ImportPage/excel_sheet_reader.dart';
import 'package:aral_project/Admin/ImportPage/import_checker.dart'
    show ImportRowStatus;
import 'package:aral_project/Admin/ImportPage/import_provider.dart'
    show ImportStep, ImportProvider;
import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:aral_project/Admin/ImportPage/location_import_checker.dart';
import 'package:aral_project/Admin/ImportPage/locations_import_repository.dart';
import 'package:aral_project/Admin/providers/locations_repository.dart';
import 'package:flutter/foundation.dart';

// ─────────────────────────────────────────────────────────────────────────
// The BRAIN of the "Shelf labels" page (the twin of ImportProvider, which is
// the brain of the items import). The screens only DRAW what is here and
// CALL its methods; they never read Firebase themselves.
//
// The flow is the same 3 steps as the items import:
//   choose  → pick the Excel file (one sheet per warehouse)
//   check   → every row is marked New / Exists / Error, then "Add"
//   labels  → the QR stickers of the shelves, ready to export as a PDF
//
// Plus "Reprint shelf labels": the picker page chooses the shelves and this
// page opens straight on the labels (nothing is saved) for a lost or damaged
// sticker.
// ─────────────────────────────────────────────────────────────────────────
class LocationsImportProvider extends ChangeNotifier {
  // `required this._locationsRepo` = a private field filled straight from the
  // parameter (callers still write `locationsRepo:`, without the underscore).
  LocationsImportProvider({
    required this._locationsRepo,
    LocationsImportRepository? importRepo,
  }) : _importRepo = importRepo ?? LocationsImportRepository();

  final LocationsRepository _locationsRepo; // the shared, read-only copy
  final LocationsImportRepository _importRepo; // reads fresh + saves

  /// How long we wait for Firebase before giving up.
  static const Duration _wait = Duration(seconds: 30);

  // ---------------- what the page remembers ----------------
  ImportStep _step = ImportStep.choose;
  String? _fileName;
  List<SheetRows>? _sheets; // the file, sheet by sheet
  int _fileRowCount = 0; // rows with data, headers not counted
  LocationCheckResult? _result;
  bool _busy = false; // true while we check / save → the button spins
  bool _reading = false; // true while the .xlsx is being read
  String? _error;

  bool _alreadyAdded = false; // the new shelves are saved (don't save twice)
  List<ShelfLabel> _labels = const [];
  int _labelNewCount = 0; // how many of the labels were just added
  bool _fromFile = false; // labels came from a file (false = from the system)
  bool _isReprint = false; // the page opened straight on the labels screen
  bool _cutGuides = true;

  // ---------------- read-only values for the screens ----------------
  ImportStep get step => _step;
  String? get fileName => _fileName;
  int get fileRowCount => _fileRowCount;
  bool get hasFile => _sheets != null;
  LocationCheckResult? get result => _result;
  bool get busy => _busy;
  bool get reading => _reading;
  String? get error => _error;
  bool get alreadyAdded => _alreadyAdded;

  /// true when the page was opened from "Reprint shelf labels": it has only
  /// the labels screen, so the 3-step bar is hidden.
  bool get isReprint => _isReprint;

  List<ShelfLabel> get labels => _labels;
  int get labelCount => _labels.length;
  int get labelNewCount => _labelNewCount;
  bool get cutGuides => _cutGuides;

  /// How many A4 sheets to print (12 labels per sheet).
  int get sheetCount => (labelCount / ImportProvider.labelsPerA4Sheet).ceil();

  // ───────────────────── STEP 1: choose the file ─────────────────────

  /// Called by the screen after the file picker returns the file's bytes.
  /// The reading happens on ANOTHER thread, so the screen keeps moving
  /// (spinner) while a big file is opened.
  Future<void> loadFile(String name, Uint8List bytes) async {
    if (_reading) return;
    _reading = true;
    _error = null;
    notifyListeners();

    try {
      // Isolate.run = "run this function on a second thread and give me the
      // result". kIsWeb = true in a browser, where isolates don't exist.
      final sheets = kIsWeb
          ? ExcelSheetReader.readSheets(bytes)
          : await Isolate.run(() => ExcelSheetReader.readSheets(bytes));
      _sheets = sheets;
      _fileName = name;
      // Every row that has something in it, in every sheet (headers skipped).
      _fileRowCount = sheets.fold<int>(
        0,
        (sum, sheet) =>
            sum +
            sheet.rows
                .skip(1)
                .where(
                  (r) =>
                      r.any((c) => c != null && c.toString().trim().isNotEmpty),
                )
                .length,
      );
      _result = null;
    } on FormatException catch (e) {
      _error = e.message; // "This file could not be read..."
    } catch (_) {
      _error =
          'This file could not be read. Please choose an .xlsx Excel file.';
    } finally {
      _reading = false;
      notifyListeners();
    }
  }

  void removeFile() {
    _sheets = null;
    _fileName = null;
    _fileRowCount = 0;
    _result = null;
    _error = null;
    notifyListeners();
  }

  // ───────────────────── STEP 2: check the rows ─────────────────────

  Future<void> checkFile() async {
    final sheets = _sheets;
    if (sheets == null || _busy) return;
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      // Read the shelves FRESH from Firebase (one read).
      final now = await _importRepo.readNow().timeout(_wait);
      final result = LocationImportChecker.check(sheets, now.codes);

      if (result.fileProblem != null) {
        // The whole file is wrong (missing column): stay on the first screen.
        _error = result.fileProblem;
      } else {
        _result = result;
        _alreadyAdded = false; // a new check = nothing saved from it yet
        _step = ImportStep.check;
      }
    } on TimeoutException {
      _error =
          'Loading the shelves took too long. Check your connection and try again.';
    } catch (_) {
      _error =
          'Could not load the shelves. Check your connection and try again.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // ───────── "Add" (button of the Check step): save the new shelves ─────────

  Future<void> addShelves() async {
    final sheets = _sheets;
    if (sheets == null || _busy || !(_result?.canImport ?? false)) return;
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      // Read again and CHECK AGAIN: someone may have added the same shelves
      // since the admin looked at the list.
      final now = await _importRepo.readNow().timeout(_wait);
      final recheck = LocationImportChecker.check(sheets, now.codes);
      final newRows = recheck.newRows;

      if (newRows.isEmpty) {
        _result = recheck;
        _error =
            'These shelves were just added by someone else. Nothing was saved.';
        return; // `finally` below still runs
      }

      await _importRepo.saveNew(newRows, now.nextKey);

      // The shared copy of the table is old now: download it again, so the
      // Reports page sees the new shelves. If this fails the shelves are
      // still saved, so the error is ignored.
      unawaited(
        _locationsRepo.loadCodes(refresh: true).catchError((_) => <String>[]),
      );

      _alreadyAdded = true;
      _result = recheck;
      _labels = [for (final row in newRows) ShelfLabel(row.code)];
      _labelNewCount = newRows.length;
      _fromFile = true;
      _step = ImportStep.labels; // straight to the labels: no middle screen
    } on StateError catch (e) {
      _error = e.message;
    } on TimeoutException {
      // IMPORTANT: Firebase keeps a write in a queue when the connection is
      // bad, so it may still be saved later. Do not tell the admin "nothing
      // was saved".
      _error =
          'Saving took too long. Do not try again yet: open the Reports '
          'page and check whether the shelves were added.';
    } catch (_) {
      _error = 'Could not save. Check your connection and try again.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // ───────────────────── Labels step ─────────────────────

  /// "Make labels for N shelves" on the Check step when the file has NO new
  /// rows but some shelves already exist: nothing is saved.
  void makeLabelsForFileShelves() {
    final seen = <String>{};
    final labels = <ShelfLabel>[];
    for (final row in _result?.rows ?? const <LocationRow>[]) {
      // Exists + not an error. `seen` keeps every code once.
      if (row.status == ImportRowStatus.exists && seen.add(row.code)) {
        labels.add(ShelfLabel(row.code));
      }
    }
    if (labels.isEmpty) return;

    _labels = labels;
    _labelNewCount = 0;
    _fromFile = true;
    _step = ImportStep.labels;
    _error = null;
    notifyListeners();
  }

  /// "Next" on the Check step after the admin stepped back from the labels:
  /// the shelves are already saved and their labels are ready in memory.
  void goToLabels() {
    if (!_alreadyAdded) return;
    _step = ImportStep.labels;
    _error = null;
    notifyListeners();
  }

  /// "Reprint shelf labels": the admin already picked the shelves on the
  /// picker page, so this page opens straight on the labels screen.
  /// Nothing is saved: these shelves are already in the system.
  void showReprint(List<String> codes) {
    if (codes.isEmpty) return;
    _labels = [for (final c in codes) ShelfLabel(c)];
    _labelNewCount = 0;
    _fromFile = false;
    _isReprint = true;
    _step = ImportStep.labels;
    _error = null;
    notifyListeners();
  }

  void toggleCutGuides() {
    _cutGuides = !_cutGuides;
    notifyListeners();
  }

  // ───────────────────── going back ─────────────────────

  /// The back arrow. Returns true when the PAGE handled it (moved to the
  /// previous screen); false → the page should simply close.
  bool goBack() {
    switch (_step) {
      case ImportStep.check:
        _step = ImportStep.choose;
      case ImportStep.labels:
        // A reprint has nothing before the labels: the page itself closes.
        if (_isReprint) return false;
        // Labels made from a file came from Check. After "Add" the Check
        // screen shows "Next" (not "Add" again), so stepping back can never
        // save the shelves twice.
        _step = _fromFile ? ImportStep.check : ImportStep.choose;
      case ImportStep.choose:
        // The first screen: nothing before it, so the page itself closes.
        return false;
    }
    _error = null;
    notifyListeners();
    return true;
  }

  /// "Choose another file" on the Check screen.
  void backToChoose() {
    _step = ImportStep.choose;
    _error = null;
    notifyListeners();
  }
}