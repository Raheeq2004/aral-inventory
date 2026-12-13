import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/Admin/ReportsPage/excel_export_services.dart';
import 'package:aral_project/Admin/ReportsPage/filter_sheets.dart';
import 'package:aral_project/Admin/ReportsPage/item_picker_page.dart';
import 'package:aral_project/Admin/ReportsPage/location_tree.dart';
import 'package:aral_project/Admin/ReportsPage/report_filters.dart';
import 'package:aral_project/Admin/ReportsPage/report_preview.dart';
import 'package:aral_project/Admin/ReportsPage/report_widgets.dart';
import 'package:aral_project/Admin/providers/items_repository.dart';
import 'package:aral_project/Admin/providers/locations_repository.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/SharedComponents/formatters.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// THE REPORTS PAGE (admin)
//
// What the page looks like (design "summary bar"):
//   • two cards choose the report: Transaction log / Stock on a date
//   • (log only) a dark All / IN / OUT switch
//   • ONE white card with the filter rows (all icons are the same green)
//   • a preview of the file: the first rows, signed numbers coloured
//   • a bar PINNED at the bottom: "4 rows ready" + the dark Export button
//
// What is different inside (performance):
//   • the filtered rows and the stock lines are computed ONCE per change
//     (see `_reportFor`), not on every rebuild of the screen;
//   • the item index is built once when the items arrive, not at every
//     rebuild.
// ─────────────────────────────────────────────────────────────────────────

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late final ItemsRepository _itemsRepo;
  late final LocationsRepository _locationsRepo;
  late final TransactionData _txData;

  ReportKind _kind = ReportKind.log;
  bool _exporting = false;

  // Each report keeps its OWN filters
  final Map<ReportKind, ReportFilters> _filtersByKind = {
    for (final k in ReportKind.values) k: const ReportFilters(),
  };
  final Map<ReportKind, List<String>> _recentKeysByKind = {
    for (final k in ReportKind.values) k: <String>[],
  };

  /// The filters of the report that is open now.
  ReportFilters get _f => _filtersByKind[_kind]!;
  set _f(ReportFilters value) => _filtersByKind[_kind] = value;

  /// keys of the last items picked in the open report (most recent first)
  List<String> get _recentKeys => _recentKeysByKind[_kind]!;

  // items: read once, then everything below is derived ONCE
  List<ItemRow> _items = const [];
  ItemIndex _index = ItemIndex(const <ItemRow>[]);
  ItemCatalog _catalog = ItemCatalog(const <ItemRow>[]);
  List<String> _finishOptions = const [];
  bool _itemsLoaded = false;
  bool _itemsRefreshing = true;
  String? _itemsError;

  /// +1 every time new items arrive. Part of the cache key below, so the
  /// report is recomputed when the items table changes.
  int _itemsVersion = 0;

  // locations
  LocationTree _tree = LocationTree(const <List<String>>[]);

  // ── the cached result of the open report ────────────────────────────
  _Report? _report;

  /// The transactions change IN PLACE (a new row is inserted, a row is
  /// edited), so their list can't be used as a cache key. Instead, we ask
  /// the provider to tell us: every time it notifies, the cache is thrown
  /// away and the next build computes the report again.
  void _dropReport() => _report = null;

  /// Fix 2.6: the app keeps only the last 90 days in memory. If this report
  /// needs older transactions, fetch them (once). When they arrive the
  /// provider notifies, the report is dropped and built again, complete.
  ///   Transaction log → from the first day of the period
  ///   Stock on a date → from that date (today needs nothing)
  void _ensureHistory(TransactionData data, DateTime now) =>
      _needsOlder(data, _f, now);

  /// The first day the report [f] needs transactions from
  /// (null = it needs none, e.g. stock for today).
  DateTime? _historyFrom(ReportFilters f, DateTime now) =>
      _kind == ReportKind.stock
      ? (f.asOf == null ? null : f.asOfDate(now))
      : f.dateRange(now).start;

  /// true = [f] needs transactions older than what is loaded. Then the
  /// download is started (once), right after this frame: starting it
  /// notifies listeners, which is not allowed in the middle of a build.
  bool _needsOlder(TransactionData data, ReportFilters f, DateTime now) {
    final from = _historyFrom(f, now);
    final loaded = data.loadedSince;
    if (from == null || loaded == null || !from.isBefore(loaded)) {
      return false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) data.loadSince(from);
    });
    return true;
  }

  @override
  void initState() {
    super.initState();
    _itemsRepo = context.read<ItemsRepository>();
    _locationsRepo = context.read<LocationsRepository>();
    _txData = context.read<TransactionData>()..addListener(_dropReport);

    // Paint at once with what the repositories already know...
    final cachedItems = _itemsRepo.cachedAll;
    if (cachedItems != null) {
      _useItems(cachedItems);
      _itemsLoaded = true;
    }
    final cachedPlaces = _locationsRepo.cachedParts;
    if (cachedPlaces != null) _tree = LocationTree(cachedPlaces);

    _refreshItems();
    _refreshLocations();
  }

  @override
  void dispose() {
    _txData.removeListener(_dropReport);
    super.dispose();
  }

  /// [force] = download even if a fresh copy is in memory (Retry button).
  Future<void> _refreshItems({bool force = false}) async {
    if (!_itemsRefreshing) setState(() => _itemsRefreshing = true);
    try {
      // The transaction list already downloaded the items when the admin
      // opened the app: reuse that copy if it is under 2 minutes old.
      final rows = await _itemsRepo.loadAll(
        maxAge: force ? null : const Duration(minutes: 2),
      );
      if (!mounted) return;
      setState(() {
        _useItems(rows);
        _itemsLoaded = true;
        _itemsRefreshing = false;
        _itemsError = null;
      });
    } catch (e) {
      debugPrint('Reports: could not load the items table: $e');
      if (!mounted) return;
      setState(() {
        _itemsRefreshing = false;
        _itemsError = '$e';
      });
    }
  }

  Future<void> _refreshLocations() async {
    try {
      final parts = await _locationsRepo.loadParts();
      if (!mounted) return;
      setState(() => _tree = LocationTree(parts));
    } catch (_) {
      // not fatal: the Location sheet falls back to the codes that appear
      // in the transactions (see _treeFor)
    }
  }

  /// Everything that depends only on the items table: computed ONCE here.
  void _useItems(List<ItemRow> rows) {
    _items = rows;
    _index = ItemIndex(rows);
    _catalog = ItemCatalog(rows);
    _itemsVersion++;
    _report = null;

    final finishes = <String>{};
    for (final r in rows) {
      if (r.color.trim().isNotEmpty) finishes.add(r.color);
    }
    _finishOptions = finishes.toList()..sort(naturalCompare);
  }

  // ── filtering ───────────────────────────────────────────────────────

  /// A shelf from a location code can be "7" or "07": always 2 digits.
  static String _padShelf(String s) =>
      int.tryParse(s) != null ? s.padLeft(2, '0') : s;

  bool _matchesTx(
    TransactionModel tx,
    ReportFilters f,
    DateTime start,
    DateTime endExclusive,
  ) {
    final t = tx.timestamp.toLocal(); // Jordan time, not UTC
    if (t.isBefore(start) || !t.isBefore(endExclusive)) return false;

    final dir = tx.direction.toUpperCase();
    if (f.operations == Operations.inOnly && dir != 'IN') return false;
    if (f.operations == Operations.outOnly && dir != 'OUT') return false;
    if (f.worker != null && tx.stockKeeperId != f.worker) return false;

    // item code + length + finish: from the row in the items table when we
    // can find it, otherwise from the transaction itself
    final row = _index.forTx(tx);
    final code = row?.code ?? tx.itemCode;
    final length = row?.length ?? tx.length;
    final color = row?.color ?? tx.color;

    if (f.items.isNotEmpty) {
      final picked = f.items.any(
        (item) => row != null
            ? row.key == item.key
            : code == item.code && sameLength(length, item.length),
      );
      if (!picked) return false;
    }
    if (!f.matchesLength(length)) return false;
    if (!f.matchesFinish(color)) return false;

    if (f.hasLocation) {
      final p = ExcelExportService.locationParts(tx.locationCode);
      if (f.warehouse != null && p[0] != f.warehouse) return false;
      if (f.rack != null && p[1] != f.rack) return false;
      if (f.shelf != null && _padShelf(p[2]) != f.shelf) return false;
    }
    return true;
  }

  List<TransactionModel> _logRows(List<TransactionModel> all, ReportFilters f) {
    final range = f.dateRange(DateTime.now());
    final start = range.start;
    final end = DateTime(range.end.year, range.end.month, range.end.day + 1);
    return all.where((tx) => _matchesTx(tx, f, start, end)).toList();
  }

  bool _matchesRow(ItemRow r, ReportFilters f) {
    if (f.items.isNotEmpty && !f.items.any((i) => i.key == r.key)) {
      return false;
    }
    if (!f.matchesLength(r.length)) return false;
    if (!f.matchesFinish(r.color)) return false;
    return true;
  }

  /// "How many rows would these filters give?" (for the sheet buttons)
  /// null = not known yet: older transactions are still downloading
  /// (fix 2.6). The sheet shows "…" and redraws when they arrive.
  int? _countFor(ReportFilters f) {
    if (_kind == ReportKind.stock) {
      var n = 0;
      for (final r in _items) {
        if (_matchesRow(r, f)) n++;
      }
      return n;
    }
    if (_needsOlder(_txData, f, DateTime.now()) || _txData.isLoading) {
      return null;
    }
    final all = _txData.transactionDataList;
    return _logRows(all, f).length;
  }

  /// The [k] newest rows, in ONE pass: O(n·k) instead of sorting everything.
  static List<TransactionModel> _newest(List<TransactionModel> rows, int k) {
    final top = <TransactionModel>[];
    for (final tx in rows) {
      var i = top.length;
      while (i > 0 && top[i - 1].timestamp.isBefore(tx.timestamp)) {
        i--;
      }
      if (i < k) {
        top.insert(i, tx);
        if (top.length > k) top.removeLast();
      }
    }
    return top;
  }

  /// The result of the open report. Computed only when something it
  /// depends on changed; otherwise the SAME object is returned, so a
  /// rebuild (a spinner, a snackbar, a scroll) costs almost nothing.
  ///
  /// The key = (which report, which filters, which day, which items).
  /// `ReportFilters` is immutable and replaced on every change, so
  /// comparing it is a cheap identity check.
  _Report _reportFor(List<TransactionModel> all, DateTime now) {
    final key = (
      _kind,
      _f,
      now.year * 10000 + now.month * 100 + now.day,
      _itemsVersion,
    );
    final cached = _report;
    if (cached != null && cached.key == key) return cached;

    final isStock = _kind == ReportKind.stock;
    final range = _f.dateRange(now);

    final logRows = isStock ? const <TransactionModel>[] : _logRows(all, _f);
    final stockLines = isStock
        ? ExcelExportService.stockAsOf(
            allItems: _items,
            items: _items.where((r) => _matchesRow(r, _f)),
            transactions: all,
            asOf: _f.asOfDate(now),
            index: _index, // built once, not at every rebuild
          )
        : const <StockLine>[];

    return _report = _Report(
      key: key,
      isStock: isStock,
      logRows: logRows,
      stockLines: stockLines,
      newest: isStock ? const [] : _newest(logRows, kPreviewRows),
      fileName: isStock
          ? ExcelExportService.stockFileNameFor(_f.asOfDate(now))
          : ExcelExportService.fileNameFor(from: range.start, to: range.end),
    );
  }

  // ── worker names ────────────────────────────────────────────────────

  /// Turns the stored id of a worker into a name (see [_WorkerNames]).
  _WorkerNames _namesOf(StaffProvider staff) {
    final me = context.read<StaffAuthService>().currentUser;
    return _WorkerNames(staff, myId: me?.uid, myName: me?.displayName);
  }

  // ── opening the sheets / pages ──────────────────────────────────────

  void _apply(ReportFilters? next) {
    if (next != null && mounted) setState(() => _f = next);
  }

  Future<void> _openPeriod() async => _apply(
    await showPeriodSheet(
      context,
      filters: _f,
      countFor: _countFor,
      refreshOn: _txData,
    ),
  );

  Future<void> _openLocation() async {
    final all = _txData.transactionDataList;
    _apply(
      await showLocationSheet(
        context,
        filters: _f,
        tree: _treeFor(all),
        countFor: _countFor,
        refreshOn: _txData,
      ),
    );
  }

  /// `locations` table
  LocationTree _treeFor(List<TransactionModel> all) => !_tree.isEmpty
      ? _tree
      : LocationTree(
          all.map((t) => ExcelExportService.locationParts(t.locationCode)),
        );

  Future<void> _openLengthFinish() async => _apply(
    await showLengthFinishSheet(
      context,
      filters: _f,
      lengths: kStandardLengths,
      finishes: _finishOptions,
      countFor: _countFor,
      refreshOn: _txData,
    ),
  );

  Future<void> _openWorker() async {
    final names = _namesOf(context.read<StaffProvider>());
    // ids stay the filter value; the sheet SHOWS the names
    final ids =
        _txData.transactionDataList
            .map((t) => t.stockKeeperId)
            .where((w) => w.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => naturalCompare(names.of(a), names.of(b)));
    _apply(
      await showWorkerSheet(
        context,
        filters: _f,
        workers: ids,
        names: {for (final id in ids) id: names.of(id)},
        countFor: _countFor,
        refreshOn: _txData,
      ),
    );
  }

  Future<void> _openItem() async {
    if (!_itemsLoaded) return;
    final recent = _recentKeys
        .map(_catalog.entryForKey)
        .whereType<ItemEntry>()
        .toList();
    final pick = await Navigator.of(context).push<ItemPick>(
      MaterialPageRoute(
        builder: (_) => ItemPickerPage(
          catalog: _catalog,
          recent: recent,
          selected: _f.items,
        ),
      ),
    );
    if (pick == null || !mounted) return;
    setState(() {
      _f = _f.copyWith(items: pick.rows);
      // the newest picks go first in "Recent" (the list keeps 5)
      for (final row in pick.rows) {
        _recentKeys
          ..remove(row.key)
          ..insert(0, row.key);
      }
      while (_recentKeys.length > 5) {
        _recentKeys.removeLast();
      }
    });
  }

  Future<void> _pickAsOf() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _f.asOfDate(now),
      firstDate: DateTime(2020),
      lastDate: now, // stock in the future makes no sense
    );
    if (picked == null || !mounted) return;
    final isToday = DateUtils.isSameDay(picked, now);
    setState(() => _f = _f.copyWith(asOf: isToday ? null : picked));
  }

  void _resetAll() {
    final kind = _kind; // Undo restores THIS report, even after a tab switch
    final before = _f;
    setState(() => _f = const ReportFilters());
    // The app's one toast (dark bar). Its Undo colour comes from the theme.
    showAppSnackBar(
      context,
      'Filters cleared',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          if (mounted) setState(() => _filtersByKind[kind] = before);
        },
      ),
    );
  }

  // ── export ──────────────────────────────────────────────────────────

  Future<void> _export(_Report report) async {
    final now = DateTime.now();
    if (report.isStock) {
      await ExcelExportService.exportStockAndNotify(
        context: context,
        lines: report.stockLines,
        items: _items,
        asOf: _f.asOfDate(now),
      );
      return;
    }

    // The Excel file shows the worker's NAME (not the stored id). Ids that
    // can't be resolved stay as they are, so a row can still be traced.
    final names = _namesOf(context.read<StaffProvider>());
    final workerNames = <String, String>{
      for (final id in {for (final t in report.logRows) t.stockKeeperId})
        id: ?names.lookup(id), // "?" = skip the entry when there is no name
    };

    final range = _f.dateRange(now);
    await ExcelExportService.exportAndNotify(
      context: context,
      transactions: report.logRows,
      items: _items,
      from: range.start,
      to: range.end,
      workerNames: workerNames,
    );
  }

  Future<void> _exportHere(_Report report) async {
    setState(() => _exporting = true);
    try {
      await _export(report);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  // ── the preview (a ReportPreview widget: see report_preview.dart) ───

  Widget _buildPreview(_Report report) {
    if (report.isStock) {
      return ReportPreview(
        fileName: report.fileName,
        totalRows: report.total,
        headers: const ['Item', 'Len', 'Stock'],
        columnFlex: const [3, 1, 1.2],
        numericColumns: const {2}, // stock numbers are plain (not coloured)
        emptyTitle: 'No items match.',
        emptyHint: 'Try fewer filters.',
        rows: [
          for (final l in report.stockLines.take(kPreviewRows))
            [
              l.item.code,
              l.item.length > 0 ? fmtLen(l.item.length) : '',
              '${l.stock}',
            ],
        ],
      );
    }

    return ReportPreview(
      fileName: report.fileName,
      totalRows: report.total,
      headers: const ['Date', 'Item', 'Move', 'Qty'],
      columnFlex: const [1.3, 3, 1, 1],
      signedColumn: 3, // "+151" green, "−200" red; IN / OUT stay plain
      rows: [
        for (final tx in report.newest)
          [
            fmtDayMonth(tx.timestamp.toLocal()),
            _index.forTx(tx)?.code ?? tx.itemCode,
            tx.direction.toUpperCase(),
            fmtSigned(tx.stockEffect),
          ],
      ],
    );
  }

  // ── build ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // watch = rebuild when the transactions (or the staff list) change
    final data = context.watch<TransactionData>();
    final staff = context.watch<StaffProvider>();

    final now = DateTime.now();
    _ensureHistory(data, now);
    final report = _reportFor(data.transactionDataList, now);
    final isStock = report.isStock;
    final total = report.total;

    final ready =
        _itemsLoaded &&
        _itemsError == null &&
        !_itemsRefreshing &&
        !data.isLoading;
    final canExport = ready && !_exporting && total > 0;

    final active = _f.activeCount(_kind);
    final asOfText = _f.asOf == null
        ? 'Today, ${fmtDayMonth(now)}'
        : fmtDate(_f.asOf!);
    final worker = _f.worker;
    final workerText = worker == null ? 'Anyone' : _namesOf(staff).of(worker);

    // The text of the pinned bar
    final barTitle = !ready
        ? 'Loading…'
        : total == 0
        ? 'No rows to export'
        : '${rowsText(total)} ready';

    return Column(
      children: [
        // the page scrolls; the export bar below does NOT
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.spaceLg,
              AppTheme.spaceMd,
              AppTheme.spaceLg,
              AppTheme.spaceLg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // choose which report
                Row(
                  children: [
                    Expanded(
                      child: _KindCard(
                        icon: Icons.swap_horiz_rounded,
                        title: 'Transaction log',
                        subtitle: 'Every IN / OUT',
                        selected: !isStock,
                        onTap: () => setState(() => _kind = ReportKind.log),
                      ),
                    ),
                    const SizedBox(width: AppTheme.spaceMd),
                    Expanded(
                      child: _KindCard(
                        icon: Icons.inventory_2_outlined,
                        title: 'Stock on a date',
                        subtitle: 'What was in stock',
                        selected: isStock,
                        onTap: () => setState(() => _kind = ReportKind.stock),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.spaceMd),

                // All / IN / OUT (log only)
                if (!isStock) ...[
                  _OperationsSwitch(
                    value: _f.operations,
                    onChanged: (v) =>
                        setState(() => _f = _f.copyWith(operations: v)),
                  ),
                  const SizedBox(height: AppTheme.spaceMd),
                ],

                // the filter rows
                _CardShell(
                  child: Column(
                    children: [
                      if (isStock)
                        _FilterRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'Date',
                          value: asOfText,
                          tone: _f.asOf == null ? _Tone.normal : _Tone.set,
                          onTap: _pickAsOf,
                        )
                      else
                        _FilterRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'Period',
                          value: _f.periodValue(now),
                          tone: _f.period == ReportPeriod.thisMonth
                              ? _Tone.normal
                              : _Tone.set,
                          onTap: _openPeriod,
                        ),
                      _FilterRow(
                        icon: Icons.inventory_2_outlined,
                        label: 'Item',
                        value: !_itemsLoaded ? 'Loading…' : _f.itemValue,
                        tone: _f.items.isEmpty ? _Tone.unset : _Tone.set,
                        onTap: _openItem,
                      ),
                      // the stock is kept per item, not per location
                      if (!isStock)
                        _FilterRow(
                          icon: Icons.location_on_outlined,
                          label: 'Location',
                          value: _f.locationValue,
                          tone: _f.hasLocation ? _Tone.set : _Tone.unset,
                          onTap: _openLocation,
                        ),
                      _FilterRow(
                        icon: Icons.straighten,
                        label: 'Length · finish',
                        value: _f.lengthFinishValue,
                        tone: (_f.lengths.isNotEmpty || _f.finishes.isNotEmpty)
                            ? _Tone.set
                            : _Tone.unset,
                        onTap: _openLengthFinish,
                        last: isStock,
                      ),
                      if (!isStock)
                        _FilterRow(
                          icon: Icons.person_outline,
                          label: 'Worker',
                          value: workerText,
                          tone: worker == null ? _Tone.unset : _Tone.set,
                          onTap: _openWorker,
                          last: true,
                        ),
                    ],
                  ),
                ),

                // "N filters on · Reset all"
                if (active > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: AppTheme.spaceXs),
                    child: Row(
                      children: [
                        Text(
                          '$active filter${active == 1 ? '' : 's'} on',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _resetAll,
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.primaryColor,
                          ),
                          child: const Text('Reset all'),
                        ),
                      ],
                    ),
                  ),

                if (_itemsError != null) ...[
                  const SizedBox(height: AppTheme.spaceMd),
                  _ErrorCard(
                    message: 'Could not read the items table.',
                    onRetry: () => _refreshItems(force: true),
                  ),
                ],
                const SizedBox(height: AppTheme.spaceMd),

                // the preview of the file
                _buildPreview(report),
              ],
            ),
          ),
        ),

        // pinned: what you are about to download + the Export button
        ExportBar(
          title: barTitle,
          subtitle: 'Excel file · .xlsx',
          enabled: canExport,
          busy: _exporting,
          onPressed: () => _exportHere(report),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// the cached result of a report
// ─────────────────────────────────────────────────────────────────────────

/// Everything the page needs from one report, computed once.
/// `key` says what it was computed FROM (see `_reportFor`).
class _Report {
  const _Report({
    required this.key,
    required this.isStock,
    required this.logRows,
    required this.stockLines,
    required this.newest,
    required this.fileName,
  });

  /// (report kind, filters, day, items version)
  final (ReportKind, ReportFilters, int, int) key;
  final bool isStock;
  final List<TransactionModel> logRows;
  final List<StockLine> stockLines;

  /// The newest few log rows (what the preview shows).
  final List<TransactionModel> newest;
  final String fileName;

  int get total => isStock ? stockLines.length : logRows.length;
}

// ─────────────────────────────────────────────────────────────────────────
// worker names
// ─────────────────────────────────────────────────────────────────────────

/// A transaction stores WHO made it as an id. The admin must never see that
/// id, so this turns it into a name:
///   1. a worker in the staff list (it also holds deactivated workers, so
///      old transactions keep their name),
///   2. the signed-in admin (a reversal is saved under the admin's id),
///   3. an old record that saved a plain word ('Admin') keeps that word.
/// (The same rules as "Logged by" on the transaction detail page.)
class _WorkerNames {
  _WorkerNames(StaffProvider staff, {this.myId, this.myName})
    : _loading = staff.isLoading,
      _byId = {for (final m in staff.approved) m.id: m.fullName};

  final String? myId;
  final String? myName;
  final bool _loading;
  final Map<String, String> _byId;

  /// The name, or `null` when this id can't be resolved to one.
  String? lookup(String id) {
    final clean = id.trim();
    if (clean.isEmpty) return null;
    final worker = _byId[clean];
    if (worker != null) return worker;
    if (clean == myId) {
      final name = (myName ?? '').trim();
      return name.isEmpty ? 'You' : name;
    }
    // A Firebase id is long and has no spaces: not a name.
    final looksLikeId = clean.length >= 20 && !clean.contains(' ');
    return looksLikeId ? null : clean;
  }

  /// What the screen shows: the name, or a safe placeholder.
  String of(String id) =>
      lookup(id) ??
      (id.trim().isEmpty ? '—' : (_loading ? '…' : 'Unknown worker'));
}

// ─────────────────────────────────────────────────────────────────────────
// small widgets of the main page
// ─────────────────────────────────────────────────────────────────────────

/// White card with the thin border (a Material, so the ripples show).
class _CardShell extends StatelessWidget {
  const _CardShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: AppTheme.surfaceColor,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: AppTheme.borderRadiusMd,
      side: BorderSide(color: AppTheme.borderColor),
    ),
    child: child,
  );
}

/// "Transaction log" / "Stock on a date".
/// Selected = soft green fill + green border. Not selected = white.
class _KindCard extends StatelessWidget {
  const _KindCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppTheme.secondaryContainer : AppTheme.surfaceColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppTheme.borderRadiusMd, // was borderRadiusLg
          side: BorderSide(
            color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
            width: selected ? AppTheme.borderMedium : AppTheme.borderThin,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _IconBubble(
                  icon: icon,
                  // on the green card the bubble turns white, so it shows
                  tint: selected ? AppTheme.surfaceColor : null,
                ),
                const SizedBox(height: AppTheme.spaceSm),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelLarge,
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// All / IN / OUT: a dark pill slides over a light track (the same look as
/// the IN / OUT switch on the transaction detail page). No colours on the
/// words: IN and OUT are black-and-white by the app's colour rule.
class _OperationsSwitch extends StatelessWidget {
  const _OperationsSwitch({required this.value, required this.onChanged});

  final Operations value;
  final ValueChanged<Operations> onChanged;

  static const _labels = {
    Operations.all: 'All',
    Operations.inOnly: 'IN',
    Operations.outOnly: 'OUT',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceXs),
      decoration: const BoxDecoration(
        color: AppTheme.borderColor,
        borderRadius: AppTheme.borderRadiusSm,
      ),
      child: Row(
        children: [
          for (final o in Operations.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: o == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(o),
                  child: AnimatedContainer(
                    duration: AppTheme.durFast,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppTheme.spaceSm,
                    ),
                    alignment: Alignment.center,
                    // AURORA: the chosen side is a MINT pill with a green
                    // outline (same as the Dashboard switch), not black.
                    decoration: BoxDecoration(
                      color: o == value
                          ? AppTheme.primaryContainer
                          : Colors.transparent,
                      borderRadius: AppTheme.borderRadiusSm,
                      border: o == value
                          ? Border.all(
                              color: AppTheme.primaryColor,
                              width: AppTheme.borderMedium,
                            )
                          : null,
                    ),
                    child: Text(
                      _labels[o]!,
                      style: text.labelLarge?.copyWith(
                        color: o == value
                            ? AppTheme.onSecondaryContainer
                            : AppTheme.textColorSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// How a row's value looks:
///  unset  -> grey ("All items", "Any")
///  normal -> dark, regular (a default that is not a filter: "This month")
///  set    -> dark + bold, and the icon bubble turns solid green
enum _Tone { unset, normal, set }

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.tone,
    required this.onTap,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final _Tone tone;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceLg,
          vertical: AppTheme.spaceMd,
        ),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: AppTheme.borderColor)),
        ),
        child: Row(
          children: [
            _IconBubble(icon: icon, solid: tone == _Tone.set),
            const SizedBox(width: AppTheme.spaceMd),
            Text(label, style: text.bodyLarge),
            const SizedBox(width: AppTheme.spaceMd),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tone == _Tone.set
                    ? text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)
                    : tone == _Tone.normal
                    ? text.bodyLarge
                    : text.bodyMedium,
              ),
            ),
            const SizedBox(width: AppTheme.spaceXs),
            const Icon(
              Icons.chevron_right,
              size: AppTheme.iconMd,
              color: AppTheme.textColorSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// A small rounded square with an icon. ONE green for every icon of the
/// page (no rainbow). [solid] = the admin set this filter: dark-green
/// fill with a white icon. Otherwise: soft green fill, green icon.
/// [tint] replaces the soft fill (used on the selected report card).
class _IconBubble extends StatelessWidget {
  const _IconBubble({required this.icon, this.solid = false, this.tint});

  final IconData icon;
  final bool solid;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppTheme.badgeSm,
      height: AppTheme.badgeSm,
      decoration: BoxDecoration(
        color: solid
            ? AppTheme.primaryColor
            : (tint ?? AppTheme.secondaryContainer),
        borderRadius: AppTheme.borderRadiusSm,
      ),
      child: Icon(
        icon,
        size: AppTheme.iconSm,
        color: solid ? AppTheme.surfaceColor : AppTheme.primaryColor,
      ),
    );
  }
}

/// Errors follow the app's rule: a RED border + a red icon + DARK text.
/// Never a coloured fill.
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: AppTheme.borderRadiusMd,
        side: BorderSide(
          color: AppTheme.errorColor,
          width: AppTheme.borderMedium,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.spaceMd,
          AppTheme.spaceSm,
          AppTheme.spaceSm,
          AppTheme.spaceSm,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: AppTheme.iconMd,
              color: AppTheme.errorColor,
            ),
            const SizedBox(width: AppTheme.spaceMd),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppTheme.textColorPrimary),
              ),
            ),
            // The error card's button calls the function passed in
            // (`onRetry`), NOT the page's `_resetAll`: `_resetAll` lives in
            // the page's State class, so this separate widget cannot see it.
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
