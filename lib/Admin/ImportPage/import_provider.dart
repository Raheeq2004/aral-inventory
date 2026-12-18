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
// The PROVIDER of the Import page = the page's memory.
// The flow has 3 steps: File → Check → Labels. "Add" is not a screen any
// more: it is the button of the Check step, and after it saves the items the
// page goes straight to the Labels step.
//
// Screens never decide anything: they show what this object holds and call
// its methods when the admin taps. Same idea as ScanFlowProvider.
// `ChangeNotifier` + `notifyListeners()` = "something changed, redraw".
// ─────────────────────────────────────────────────────────────────────────

/// Which screen of the flow we are on.
enum ImportStep { choose, check, labels }

/// Which rows the list on the Check screen shows.
/// `issues` = Exists + Errors (the rows that will NOT be added).
enum ImportFilter { all, newItems, exists, errors, issues }

/// Where the labels come from:
///   newItems → the items just added (+ optionally existing ones from the file)
///   existing → the file only holds items that are ALREADY in the database
///   reprint  → picked by code on the "Reprint labels" page
enum LabelSource { newItems, existing, reprint }

enum LabelSize { a4, thermal }

class ImportProvider extends ChangeNotifier {
  // The initializer list (after the colon) sets the private fields.
  ImportProvider({required this._itemsRepo, ItemsImportRepository? importRepo})
    : _importRepo = importRepo ?? ItemsImportRepository();

  final ItemsRepository _itemsRepo;
  final ItemsImportRepository _importRepo;

  /// 70 × 67.7 mm labels (Sorex 070067), 3 columns × 4 rows on an A4 sheet.
  static const int labelsPerA4Sheet = 12;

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

  // The items that are ALREADY in the database and match a row of the sheet
  // marked "Exists" (one item once, even if the sheet repeats it). Their ids
  // are what a QR label needs, so we can make labels for them without
  // adding anything.
  List<ItemRow> _existingItems = const [];

  // "Also make labels for the existing items" (the checkbox on Check).
  bool _includeExisting = false;

  // How many of the labels belong to NEW items / to EXISTING items (the
  // Labels screen tells the admin).
  int _labelNewCount = 0;
  int _labelExistingCount = 0;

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
  bool get includeExisting => _includeExisting;

  /// How many items of the sheet are already in the database (labels can be
  /// made for them).
  int get existingLabelCount => _existingItems.length;
  int get labelNewCount => _labelNewCount;
  int get labelExistingCount => _labelExistingCount;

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
        _existingItems = _matchExisting(result, existing);
        _includeExisting = false;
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

  /// For every row marked "Exists", finds the item in the database (same
  /// code + same length) and returns those items, each ONCE.
  /// A row repeated inside the file, but not in the database, has no match
  /// and is not returned.
  List<ItemRow> _matchExisting(
    ImportCheckResult result,
    List<ItemRow> inDatabase,
  ) {
    // key → the database item. putIfAbsent: if two rows share a key, the
    // first one wins.
    final byKey = <String, ItemRow>{};
    for (final item in inDatabase) {
      byKey.putIfAbsent(
        ImportChecker.keyOf(item.code, item.length),
        () => item,
      );
    }

    final found = <int, ItemRow>{}; // id → item (a Map = no double entries)
    for (final row in result.rows) {
      if (row.status != ImportRowStatus.exists) continue;
      final item = byKey[ImportChecker.keyOf(row.code, row.length)];
      final id = item?.id;
      if (item != null && id != null) found[id] = item;
    }
    return found.values.toList();
  }

  /// The checkbox "Also make labels for the existing items".
  void toggleIncludeExisting() {
    _includeExisting = !_includeExisting;
    notifyListeners();
  }

  /// Tap on a result tile: pick that filter, tap it again to see all.
  void toggleFilter(ImportFilter f) {
    _filter = _filter == f ? ImportFilter.all : f;
    notifyListeners();
  }

  // ───────── "Add" (button of the Check step): save the new items ─────────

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
        _existingItems = _matchExisting(recheck, fresh);
        _error =
            'These items were just added by someone else. Nothing was saved.';
        return; // `finally` below still runs
      }

      // Items that were in the database BEFORE this save (taken from the
      // fresh read, so their ids are right).
      final existingNow = _matchExisting(recheck, fresh);

      final saved = await _importRepo.saveNew(newRows, fresh);
      _saved = saved;
      _alreadyAdded = true;
      _result = recheck;
      _existingItems = existingNow;

      // Ids were given in the same order as newRows.
      final labels = <LabelItem>[
        for (var i = 0; i < newRows.length; i++)
          LabelItem(
            id: saved.firstId + i,
            code: newRows[i].code,
            length: newRows[i].length,
            color: newRows[i].color,
          ),
      ];

      // The admin ticked "Also make labels for the existing items".
      var existingAdded = 0;
      if (_includeExisting) {
        for (final row in existingNow) {
          final label = LabelItem.fromRow(row);
          if (label != null) {
            labels.add(label);
            existingAdded++;
          }
        }
        labels.sort((a, b) => a.id.compareTo(b.id));
      }

      _labelItems = labels;
      _labelNewCount = newRows.length;
      _labelExistingCount = existingAdded;
      _labelSource = LabelSource.newItems;
      _step = ImportStep.labels; // straight to the labels: no middle screen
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

  // ───────────────────── Labels step ─────────────────────

  /// "Make labels for N items" on the Check step when the file has NO new
  /// rows but some items already exist: nothing is saved, we only make the
  /// labels of the items that are already in the database.
  void makeLabelsForExisting() {
    final labels = <LabelItem>[];
    for (final row in _existingItems) {
      final label = LabelItem.fromRow(row);
      if (label != null) labels.add(label);
    }
    if (labels.isEmpty) return;

    labels.sort((a, b) => a.id.compareTo(b.id));
    _labelItems = labels;
    _labelNewCount = 0;
    _labelExistingCount = labels.length;
    _labelSource = LabelSource.existing;
    _step = ImportStep.labels;
    _error = null;
    notifyListeners();
  }

  /// "Next" on the Check step after the admin stepped back from the labels:
  /// the items are already saved and their labels are ready in memory.
  void goToLabels() {
    if (!_alreadyAdded) return;
    _step = ImportStep.labels;
    _error = null;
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
    _labelNewCount = 0;
    _labelExistingCount = labels.length;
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
        // Reprint came from the first screen; the other two come from Check.
        // After "Add" the Check screen shows "Next" (not "Add" again), so
        // stepping back can never save the items twice.
        _step = _labelSource == LabelSource.reprint
            ? ImportStep.choose
            : ImportStep.check;
      case ImportStep.choose:
        // The first screen: nothing before it, so the page itself closes.
        return false;
    }
    _error = null;
    notifyListeners();
    return true;
  }

  /// "Change file" on the Check screen.
  void backToChoose() {
    _step = ImportStep.choose;
    _error = null;
    notifyListeners();
  }
}
