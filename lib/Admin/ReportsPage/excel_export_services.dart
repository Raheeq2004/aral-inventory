import 'location_tree.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/SharedComponents/formatters.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

class StockLine {
  final ItemRow item;
  final int stock;
  const StockLine(this.item, this.stock);
}

/// Finds the `items` row of a transaction: by item id first (the primary
/// key), otherwise by item code + length (old transactions).
class ItemIndex {
  ItemIndex(Iterable<ItemRow> items) {
    for (final r in items) {
      final id = ExcelExportService.idOf(r);
      if (id != null) _byId[id] = r;
      _byCode.putIfAbsent(r.code, () => []).add(r);
    }
  }

  final Map<int, ItemRow> _byId = {};
  final Map<String, List<ItemRow>> _byCode = {};

  String codeOf(TransactionModel tx) => forTx(tx)?.code ?? tx.itemCode;

  List<TransactionModel> ordered(List<TransactionModel> transactions) {
    return [...transactions]..sort((a, b) {
      final left = codeOf(a);
      final right = codeOf(b);
      if (left != right) {
        final order = naturalCompare(left, right);
        return order == 0 ? left.compareTo(right) : order;
      }
      final time = a.timestamp.compareTo(b.timestamp);
      return time == 0 ? a.numericId.compareTo(b.numericId) : time;
    });
  }

  ItemRow? forTx(TransactionModel tx) {
    final id = tx.itemId;
    if (id != null) {
      final row = _byId[id];
      if (row != null) return row;
    }
    final sameCode = _byCode[tx.itemCode];
    if (sameCode == null) return null;
    for (final r in sameCode) {
      if ((r.length - tx.length).abs() < 0.001) return r;
    }
    return (sameCode.length == 1 && tx.length <= 0) ? sameCode.first : null;
  }
}

/// build the .xlsx files
class ExcelExportService {
  ExcelExportService._();

  // helpers
  /// The primary key of an item row.
  static int? idOf(ItemRow r) => (r.data['id'] as num?)?.toInt();

  /// Location codes look like "WH1-A1-01" (or "WH1 / A1 / 01").
  /// Split on dashes, slashes or spaces -> [warehouse, rack, shelf].
  /// Always returns 3 items ('' when a part is missing).
  static List<String> locationParts(String locationCode) {
    final parts = locationCode
        .trim()
        .split(RegExp(r'[\s/\-]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p.toUpperCase())
        .toList();
    return [for (var i = 0; i < 3; i++) i < parts.length ? parts[i] : ''];
  }

  /// transactions_17-10-2026.xlsx
  /// transactions_01-10-2026_17-10-2026.xlsx   (year on both dates)
  static String fileNameFor({DateTime? from, DateTime? to}) {
    if (from == null || to == null) {
      return 'transactions_${fmtFileDate(DateTime.now())}.xlsx';
    }
    final sameDay =
        from.year == to.year && from.month == to.month && from.day == to.day;
    if (sameDay) return 'transactions_${fmtFileDate(to)}.xlsx';
    return 'transactions_${fmtFileDate(from)}_${fmtFileDate(to)}.xlsx';
  }

  /// stock_17-10-2026.xlsx
  static String stockFileNameFor(DateTime asOf) =>
      'stock_${fmtFileDate(asOf)}.xlsx';

  /// Type exactly as it is written in the db, just tidied:
  /// "issue_out" -> "Issue Out", "Purchase Receipt" stays "Purchase Receipt".
  static String englishType(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return '';
    if (t.contains('_') || t == t.toLowerCase()) {
      return t
          .split(RegExp(r'[_\s]+'))
          .where((w) => w.isNotEmpty)
          .map((w) => w[0].toUpperCase() + w.substring(1))
          .join(' ');
    }
    return t;
  }

  // ITEM PROPERTIES  (every report shows ALL of them)

  // shown first, in this order (if the items table has them)
  static const List<String> _firstKeys = [
    'Item Code',
    'COLOR',
    'Length',
    'UOM Code',
    'SW',
  ];

  // NOT listed as normal properties:
  //  id            -> has its own "Item ID" column (the primary key)
  //  Name / name   -> product name is removed from the reports
  //  Stock / Quantity -> this IS the stock, it gets its own column
  static const Set<String> _skipKeys = {
    'id',
    'Name',
    'name',
    'Stock',
    'Quantity',
  };

  /// Every property name found in the items table (ALL of them, dynamic),
  /// known ones first, the rest A-Z.
  static List<String> propertyKeys(Iterable<ItemRow> items) {
    final found = <String>{};
    for (final r in items) {
      found.addAll(r.data.keys);
    }
    found.removeAll(_skipKeys);
    final first = _firstKeys.where(found.contains).toList();
    final rest = found.where((k) => !_firstKeys.contains(k)).toList()..sort();
    return [...first, ...rest];
  }

  static xl.CellValue _cell(Object? v) {
    if (v == null) return xl.TextCellValue('');
    if (v is int) return xl.IntCellValue(v);
    if (v is num) return xl.DoubleCellValue(v.toDouble());
    return xl.TextCellValue('$v');
  }

  // STOCK ON A DATE

  /// The `items` table keeps each item's stock RIGHT NOW (row.quantity).
  /// Stock at the end of [asOf] = stock now, minus everything that moved
  /// AFTER that day (IN counts +, OUT counts -). Every row in [items] is
  /// listed, also the ones with zero stock.
  /// [allItems] is only used to find the item of each transaction.
  static List<StockLine> stockAsOf({
    required Iterable<ItemRow> allItems,
    required Iterable<ItemRow> items,
    required Iterable<TransactionModel> transactions,
    required DateTime asOf,
    ItemIndex? index, // pass one you already built (saves rebuilding it)
  }) {
    final endExclusive = DateTime(asOf.year, asOf.month, asOf.day + 1);
    final lookup = index ?? ItemIndex(allItems);

    final movedAfter = <String, int>{}; // item row key -> net movement
    for (final tx in transactions) {
      if (tx.timestamp.toLocal().isBefore(endExclusive)) continue;
      final row = lookup.forTx(tx);
      if (row == null) continue;
      movedAfter[row.key] = (movedAfter[row.key] ?? 0) + tx.stockEffect;
    }

    final lines = [
      for (final r in items)
        StockLine(r, r.quantity - (movedAfter[r.key] ?? 0)),
    ];
    lines.sort((a, b) {
      final byCode = a.item.code.compareTo(b.item.code);
      return byCode != 0 ? byCode : a.item.length.compareTo(b.item.length);
    });
    return lines;
  }

  // building the file

  /// creates excel file; returns path on mobile/desktop, null on web
  static Future<String?> _buildFile({
    required String fileName,
    required List<String> headers,
    required List<List<xl.CellValue?>> rows,
    required List<String> summary,
    Map<int, String> groups = const {},
    Set<int> wideColumns = const {},
  }) async {
    final book = xl.Excel.createExcel();
    const sheetName = 'Report';
    book.rename('Sheet1', sheetName);
    final sheet = book[sheetName];

    // The header is the brand's dark green. The Excel library wants a hex
    // text like "#094F40", so we build it from the theme colour (one source
    // of truth: change green800 in theme.dart and the Excel follows).
    final headerHex =
        '#${(AppTheme.green800.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final headerStyle = xl.CellStyle(
      bold: true,
      fontColorHex: xl.ExcelColor.white,
      backgroundColorHex: xl.ExcelColor.fromHexString(headerHex),
    );
    void banner(String text, {bool primary = false}) {
      final row = sheet.maxRows;
      final start = xl.CellIndex.indexByColumnRow(
        columnIndex: 0,
        rowIndex: row,
      );
      final end = xl.CellIndex.indexByColumnRow(
        columnIndex: headers.length - 1,
        rowIndex: row,
      );
      sheet.merge(start, end);
      final cell = sheet.cell(start);
      cell.value = xl.TextCellValue(text);
      cell.cellStyle = primary ? headerStyle : xl.CellStyle(bold: true);
      sheet.setRowHeight(row, 21);
    }

    for (final line in summary) {
      banner(line, primary: line == summary.first);
    }
    for (var c = 0; c < headers.length; c++) {
      final cell = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: summary.length),
      );
      cell.value = xl.TextCellValue(headers[c]);
      cell.cellStyle = headerStyle;
      sheet.setColumnWidth(c, wideColumns.contains(c) ? 28 : 16);
    }

    for (var i = 0; i < rows.length; i++) {
      final group = groups[i];
      if (group != null) banner(group);
      sheet.appendRow(rows[i]);
    }

    final bytes = book.encode();
    if (bytes == null) throw Exception('Could not create the Excel file');

    // web: normal browser download
    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: fileName.replaceAll('.xlsx', ''),
        bytes: Uint8List.fromList(bytes),
        ext: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );
      return null;
    }

    // mobile / desktop
    Directory? dir;
    if (Platform.isAndroid) dir = await getExternalStorageDirectory();
    dir ??= await getApplicationDocumentsDirectory();

    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  // REPORT 1: transaction log

  static Future<bool> exportAndNotify({
    required BuildContext context,
    required List<TransactionModel> transactions,
    bool singleItemSelected = false,
    required List<ItemRow> items, // the whole items table
    DateTime? from,
    DateTime? to,
    // stored worker id -> name. An id that is not in the map stays as it is.
    Map<String, String> workerNames = const {},
  }) {
    final index = ItemIndex(items);
    final keys = propertyKeys(items);
    if (singleItemSelected) keys.remove('Item Code');

    final headers = [
      'Date',
      'Item ID',
      ...keys,
      'Item stock (now)',
      'Location', // one code (e.g. WH1-B3-15) already says all three
      'Worker',
      'IN',
      'OUT',
      'Type',
      'Notes',
    ];

    final sorted = index.ordered(transactions);
    final groups = <int, String>{};
    final rows = <List<xl.CellValue?>>[];
    String? previous;
    var incoming = 0;
    var outgoing = 0;
    for (final tx in sorted) {
      final code = index.codeOf(tx);
      if (code != previous) {
        groups[rows.length] = 'Item • $code';
        previous = code;
      }
      final item = index.forTx(tx);
      final direction = tx.direction.toUpperCase();
      final quantity = tx.quantity.abs();
      if (direction == 'IN') incoming += quantity;
      if (direction == 'OUT') outgoing += quantity;

      rows.add([
        xl.TextCellValue(fmtIsoDate(tx.timestamp.toLocal())),
        _cell(item != null ? idOf(item) : tx.itemId),
        for (final k in keys)
          _cell(
            item?.data[k] ??
                (k == 'Item Code' && tx.itemCode.isNotEmpty
                    ? tx.itemCode
                    : null),
          ),
        _cell(item?.quantity),
        xl.TextCellValue(tx.locationCode),
        xl.TextCellValue(workerNames[tx.stockKeeperId] ?? tx.stockKeeperId),
        direction == 'IN' ? xl.IntCellValue(quantity) : null,
        direction == 'OUT' ? xl.IntCellValue(quantity) : null,
        xl.TextCellValue(englishType(tx.type)),
        // Notes: is this row reversed, or is it a reversal?
        xl.TextCellValue(
          tx.reversed
              ? 'Reversed${tx.reversalId != null ? ' (by ${tx.reversalId})' : ''}'
              : tx.isReversal
              ? 'Reversal of ${tx.reversalOf ?? '-'}'
              : '',
        ),
      ]);
    }

    return _saveAndNotify(
      context: context,
      fileName: fileNameFor(from: from, to: to),
      headers: headers,
      rows: rows,
      summary: [
        groups.length == 1
            ? 'Transaction report • Item ${index.codeOf(sorted.first)}'
            : 'Transaction report',
        if (from != null && to != null)
          'Period  ${fmtIsoDate(from)} to ${fmtIsoDate(to)}',
        'Items  ${groups.length}     Transactions  ${rows.length}     IN  $incoming     OUT  $outgoing',
      ],
      groups: groups.length > 1 ? groups : const {},
      wideColumns: {
        headers.indexOf('Location'),
        headers.indexOf('Type'),
        headers.indexOf('Notes'),
      },
    );
  }

  // REPORT 2: stock on a date (every item, even with zero stock)

  static Future<bool> exportStockAndNotify({
    required BuildContext context,
    required List<StockLine> lines,
    bool singleItemSelected = false,
    required List<ItemRow> items, // the whole items table (for the columns)
    required DateTime asOf,
  }) {
    final keys = propertyKeys(items);
    if (singleItemSelected) keys.remove('Item Code');
    final headers = ['Item ID', ...keys, 'Stock (as of ${fmtFileDate(asOf)})'];

    final rows = <List<xl.CellValue>>[
      for (final l in lines)
        [
          _cell(idOf(l.item)),
          for (final k in keys) _cell(l.item.data[k]),
          xl.IntCellValue(l.stock),
        ],
    ];

    return _saveAndNotify(
      context: context,
      fileName: stockFileNameFor(asOf),
      summary: [
        lines.map((l) => l.item.code).toSet().length == 1
            ? 'Stock report • Item ${lines.first.item.code}'
            : 'Stock report',
        'As of  ${fmtIsoDate(asOf)}',
        'Stock rows  ${lines.length}     Total stock  ${lines.fold<int>(0, (sum, l) => sum + l.stock)}',
      ],
      headers: headers,
      rows: rows,
    );
  }

  /// Builds the file, then shows the app's toast: "[file name] saved" with
  /// an OPEN button (or "Export failed" if something went wrong).
  static Future<bool> _saveAndNotify({
    required BuildContext context,
    required String fileName,
    required List<String> headers,
    required List<List<xl.CellValue?>> rows,
    required List<String> summary,
    Map<int, String> groups = const {},
    Set<int> wideColumns = const {},
  }) async {
    try {
      final path = await _buildFile(
        fileName: fileName,
        headers: headers,
        rows: rows,
        summary: summary,
        groups: groups,
        wideColumns: wideColumns,
      );
      // The page may have been closed while the file was being built.
      if (!context.mounted) return true;
      showAppSnackBar(
        context,
        '$fileName saved',
        isSuccess: true,
        action: path == null
            ? null
            : SnackBarAction(
                label: 'OPEN',
                onPressed: () => OpenFilex.open(path),
              ),
      );
      return true;
    } catch (e) {
      if (!context.mounted) return false;
      showAppSnackBar(context, 'Export failed: $e', isError: true);
      return false;
    }
  }
}
