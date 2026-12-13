import 'dart:async';
import 'dart:isolate';

import 'package:aral_project/Admin/ImportPage/excel_sheet_reader.dart';
import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/ImportPage/items_import_repository.dart';
import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/providers/items_repository.dart';
import 'package:flutter/foundation.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 3 of the Import page: the PROVIDER = the page's memory.
//
// Screens never decide anything: they show what this object holds and call
// its methods when the admin taps. Same idea as ScanFlowProvider.
// `ChangeNotifier` + `notifyListeners()` = "something changed, redraw".
// ─────────────────────────────────────────────────────────────────────────

/// Which screen of the flow we are on.
enum ImportStep { choose, check, added, labels }

/// Which rows the list on the Check screen shows.
/// `issues` = Exists + Errors (the rows that will NOT be added).
enum ImportFilter { all, newItems, exists, errors, issues }

/// Where the labels come from.
enum LabelSource { newItems, reprint }

enum LabelSize { a4, thermal }

class ImportProvider extends ChangeNotifier {
  // The initializer list (after the colon) sets the private fields.
  ImportProvider({required this._itemsRepo, ItemsImportRepository? importRepo})
    : _importRepo = importRepo ?? ItemsImportRepository();

  final ItemsRepository _itemsRepo;
  final ItemsImportRepository _importRepo;

  /// 70 × 37 mm labels, 3 columns × 8 rows on an A4 sheet.
  static const int labelsPerA4Sheet = 24;

  /// How long we wait for Firebase before giving up.
  static const Duration _wait = Duration(seconds: 30);

  // ---------------- what the page remembers ----------------
  ImportStep _step = ImportStep.choose;
  String? _fileName;
  List<List<Object?>>? _sheet; // the file as plain rows (header first)
  int _fileRowCount = 0; // rows with data, header not counted
  ImportCheckResult? _result;
  ImportFilter _filter = ImportFilter.all;
  bool _busy = false; // true while we read/save → the button shows a spinner
  bool _reading = false; // true while the .xlsx is being read (other thread)
  String? _error; // a message for the admin (null = no problem)
  ImportSaveResult? _saved;

  // True after the items were saved. If the admin steps BACK to the Check
  // screen, the page must not offer "Add" again (that would try to save the
  // same items twice), so the Check screen shows "Next" instead.
  bool _alreadyAdded = false;

  LabelSource _labelSource = LabelSource.newItems;
  List<LabelItem> _labelItems = const [];
  LabelSize _labelSize = LabelSize.a4;
  bool _cutGuides = true;

  // ---------------- read-only values for the screens ----------------
  ImportStep get step => _step;
  String? get fileName => _fileName;
  bool get hasFile => _sheet != null;
  int get fileRowCount => _fileRowCount;
  ImportCheckResult? get result => _result;
  ImportFilter get filter => _filter;
  bool get busy => _busy;
  bool get reading => _reading;
  String? get error => _error;
  ImportSaveResult? get saved => _saved;
  bool get alreadyAdded => _alreadyAdded;

  LabelSource get labelSource => _labelSource;
  List<LabelItem> get labelItems => _labelItems;
  LabelSize get labelSize => _labelSize;
  bool get cutGuides => _cutGuides;
  int get labelCount => _labelItems.length;

  /// A4: how many sheets to print. Thermal: one sticker per label.
  int get sheetCount => (labelCount / labelsPerA4Sheet).ceil();

  // A "cache": the last answer is kept, so redrawing the screen does not sort
  // the whole list again. It is only recomputed when the result or the filter
  // changed, so it can never show stale rows.
  List<ImportRow>? _visibleCache;
  ImportCheckResult? _cacheResult;
  ImportFilter? _cacheFilter;

  /// The rows the Check screen shows for the chosen filter.
  List<ImportRow> get visibleRows {
    final cached = _visibleCache;
    if (cached != null &&
        identical(_cacheResult, _result) && // the very same result object
        _cacheFilter == _filter) {
      return cached;
    }

    final rows = _result?.rows ?? const <ImportRow>[];
    bool keep(ImportRow r) => switch (_filter) {
      ImportFilter.all => true,
      ImportFilter.newItems => r.status == ImportRowStatus.newItem,
      ImportFilter.exists => r.status == ImportRowStatus.exists,
      ImportFilter.errors => r.status == ImportRowStatus.error,
      ImportFilter.issues => r.status != ImportRowStatus.newItem,
    };
    // Errors first, then Exists, then New (problems must be seen first).
    final list = rows.where(keep).toList()
      ..sort(
        (a, b) => a.status.index == b.status.index
            ? a.rowNumber.compareTo(b.rowNumber)
            : _severity(b.status).compareTo(_severity(a.status)),
      );

    _cacheResult = _result;
    _cacheFilter = _filter;
    return _visibleCache = list;
  }

  static int _severity(ImportRowStatus s) => switch (s) {
    ImportRowStatus.error => 2,
    ImportRowStatus.exists => 1,
    ImportRowStatus.newItem => 0,
  };

  // ───────────────────── STEP 1: choose the file ─────────────────────

  /// Called by the screen after the file picker returns the file's bytes.
  /// `async`: the reading happens on ANOTHER thread, so the screen keeps
  /// moving (spinner) while a big file is opened.
  Future<void> loadFile(String name, Uint8List bytes) async {
    if (_reading) return;
    _reading = true;
    _error = null;
    notifyListeners();

    try {
      // Isolate.run = "run this function on a second thread and give me the
      // result". Only plain data (the bytes, the rows) travels between them.
      // kIsWeb = true in a browser, where isolates don't exist: there we
      // simply run the work on the same thread.
      final sheet = kIsWeb
          ? ExcelSheetReader.read(bytes)
          : await Isolate.run(() => ExcelSheetReader.read(bytes));
      _sheet = sheet;
      _fileName = name;
      _fileRowCount = sheet
          .skip(1) // skip the header row
          .where(
            (r) => r.any((c) => c != null && c.toString().trim().isNotEmpty),
          )
          .length;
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
    _sheet = null;
    _fileName = null;
    _fileRowCount = 0;
    _result = null;
    _error = null;
    notifyListeners();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  // ───────────────────── STEP 2: check the rows ─────────────────────

  Future<void> checkFile() async {
    final sheet = _sheet;
    if (sheet == null || _busy) return;
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      // Read the items FRESH from Firebase (one read).
      final existing = await _itemsRepo.loadAll().timeout(_wait);
      final result = ImportChecker.check(sheet, existing);

      if (result.fileProblem != null) {
        // The whole file is wrong (missing column): stay on the first screen.
        _error = result.fileProblem;
      } else {
        _result = result;
        _filter = ImportFilter.all;
        _alreadyAdded = false; // a new check = nothing saved from it yet
        _step = ImportStep.check;
      }
    } on TimeoutException {
      _error = 'Loading the items took too long. Check your connection and try again.';
    } catch (_) {
      _error = 'Could not load the items. Check your connection and try again.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Tap on a result tile: pick that filter, tap it again to see all.
  void toggleFilter(ImportFilter f) {
    _filter = _filter == f ? ImportFilter.all : f;
    notifyListeners();
  }

  // ───────────────────── STEP 3: save the new items ─────────────────────

  Future<void> addItems() async {
    final sheet = _sheet;
    if (sheet == null || _busy || !(_result?.canImport ?? false)) return;
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      // Read again and CHECK AGAIN: someone may have added the same items
      // since the admin looked at the list.
      final fresh = await _itemsRepo.loadAll().timeout(_wait);
      final recheck = ImportChecker.check(sheet, fresh);
      final newRows = recheck.newRows;

      if (newRows.isEmpty) {
        _result = recheck;
        _error =
            'These items were just added by someone else. Nothing was saved.';
        return; // `finally` below still runs
      }

      final saved = await _importRepo.saveNew(newRows, fresh);
      _saved = saved;
      _alreadyAdded = true;
      _result = recheck;

      // Ids were given in the same order as newRows.
      _labelItems = [
        for (var i = 0; i < newRows.length; i++)
          LabelItem(
            id: saved.firstId + i,
            code: newRows[i].code,
            length: newRows[i].length,
            color: newRows[i].color,
          ),
      ];
      _labelSource = LabelSource.newItems;
      _step = ImportStep.added;
    } on StateError catch (e) {
      _error = e.message; // e.g. "items/1200 is already used..."
    } on TimeoutException {
      // IMPORTANT: Firebase keeps a write in a queue when the connection is
      // bad, so it may still be saved later. Do not tell the admin "nothing
      // was saved".
      _error =
          'Saving took too long. Do not try again yet: open the items list '
          'and check whether they were added.';
    } catch (_) {
      _error = 'Could not save. Check your connection and try again.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // ───────────────────── STEP 4: labels ─────────────────────

  void makeLabels() {
    // The labels of the items just added are already in [_labelItems].
    _labelSource = LabelSource.newItems;
    _step = ImportStep.labels;
    notifyListeners();
  }

  /// "Reprint labels", part 1: read every item from the database, so the
  /// admin can pick from them. Returns null when it failed (the reason is in
  /// [error], and the Choose screen shows it).
  ///
  /// The screen builds the picker's search index from this list, because
  /// the picker is shared with the Reports page.
  Future<List<ItemRow>?> loadAllItems() async {
    if (_busy) return null;
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      return await _itemsRepo.loadAll().timeout(_wait);
    } on TimeoutException {
      _error = 'Loading the items took too long. Check your connection and try again.';
    } catch (_) {
      _error = 'Could not load the items. Check your connection and try again.';
    } finally {
      _busy = false;
      notifyListeners();
    }
    return null;
  }

  /// "Reprint labels", part 1 (NEW): look up the items that have this code.
  /// The admin types the code (and the length) on the reprint page; that
  /// page calls this for each row, so we never download the whole table.
  /// The code is cleaned the same way the importer saves it: no spaces and
  /// UPPER case.
  ///
  /// Fix 3.6: uses the same query as the scanner (ItemsRepository).
  Future<List<ItemRow>> findItemsByCode(String code) => _itemsRepo
      .findAllByCode(code.trim().toUpperCase())
      .timeout(const Duration(seconds: 20));

  /// "Reprint labels", part 2: make labels for the items that were found.
  /// The reprint page only returns items that exist, so there is no "not
  /// found" case to handle here.
  void previewReprintItems(List<ItemRow> picked) {
    final labels = <LabelItem>[];
    for (final row in picked) {
      // fromRow returns null for a row without an id (it can't have a QR).
      final item = LabelItem.fromRow(row);
      if (item != null) labels.add(item);
    }
    if (labels.isEmpty) return;

    labels.sort((a, b) => a.id.compareTo(b.id));
    _labelItems = labels;
    _labelSource = LabelSource.reprint;
    _step = ImportStep.labels;
    _error = null;
    notifyListeners();
  }

  void setLabelSize(LabelSize size) {
    _labelSize = size;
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
        _step = _labelSource == LabelSource.reprint
            ? ImportStep.choose
            : ImportStep.added;
      case ImportStep.added:
        // One step back = the Check list again. It is safe: `_alreadyAdded`
        // is true, so that screen offers "Next" and NOT "Add" (no double
        // save). Without a result there is nothing to show: close the page.
        if (_result == null) return false;
        _step = ImportStep.check;
      case ImportStep.choose:
        // The first screen: nothing before it, so the page itself closes.
        return false;
    }
    _error = null;
    notifyListeners();
    return true;
  }

  /// "Next" on the Check screen after the admin stepped back to it: the
  /// items are already saved, so just show the "added" screen again.
  void goToAdded() {
    if (!_alreadyAdded) return;
    _step = ImportStep.added;
    _error = null;
    notifyListeners();
  }

  /// "Change file" on the Check screen.
  void backToChoose() {
    _step = ImportStep.choose;
    _error = null;
    notifyListeners();
  }
}
