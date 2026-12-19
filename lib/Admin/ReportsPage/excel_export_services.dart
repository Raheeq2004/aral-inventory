import 'dart:io';
import 'dart:typed_data';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/Models/transaction_types.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/SharedComponents/formatters.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'location_tree.dart';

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

  String heading(ItemRow item) {
    if ((_byCode[item.code]?.length ?? 0) < 2) return item.code;
    return '${item.code} • ${item.length} m';
  }

  String codeOf(TransactionModel tx) {
    final item = forTx(tx);
    return item == null ? tx.itemCode : heading(item);
  }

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
class ReportLine {
  const ReportLine(
    this.code,
    this.date,
    this.incoming,
    this.outgoing,
    this.type,
    this.stock,
  );
  final String code, type;
  final DateTime date;
  final int? incoming, outgoing, stock;
}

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

  static const columns = ['Date', 'IN', 'OUT', 'Type', 'Stock'];

  // Start at current stock and undo every later movement, including
  // movements outside the reporting period or hidden by other filters.
  static List<ReportLine> movements(
    ItemIndex index,
    List<TransactionModel> history,
    List<TransactionModel> visible,
  ) {
    if (visible.isEmpty) return [];
    final wanted = Set<TransactionModel>.identity()..addAll(visible);
    final balances = <String, int>{};
    final after = Map<TransactionModel, int>.identity();
    final newestFirst = [...history]
      ..sort((a, b) {
        final time = b.timestamp.compareTo(a.timestamp);
        return time != 0 ? time : b.numericId.compareTo(a.numericId);
      });
    for (final tx in newestFirst) {
      final item = index.forTx(tx);
      if (item == null) continue;
      final balance = balances[item.key] ?? item.quantity;
      if (wanted.contains(tx)) after[tx] = balance;
      balances[item.key] = balance - tx.stockEffect;
    }
    return index.ordered(visible).map((tx) {
      final direction = tx.direction.toUpperCase();
      return ReportLine(
        index.codeOf(tx),
        tx.timestamp.toLocal(),
        direction == 'IN' ? tx.quantity.abs() : null,
        direction == 'OUT' ? tx.quantity.abs() : null,
        typeDisplay(tx.type, direction),
        after[tx],
      );
    }).toList();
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

  static Uint8List _encodeBook({
    required List<String> headers,
    required Iterable<List<xl.CellValue?>> rows,
    required List<String> summary,
    required String headerHex,
    Map<int, String> groups = const {},
    Set<int> wideColumns = const {},
  }) {
    final book = xl.Excel.createExcel();
    const sheetName = 'Report';
    book.rename('Sheet1', sheetName);
    final sheet = book[sheetName];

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

    var i = 0;
    for (final row in rows) {
      final group = groups[i++];
      if (group != null) banner(group);
      sheet.appendRow(row);
    }

    final bytes = book.encode();
    if (bytes == null) throw Exception('Could not create the Excel file');

    return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  }

  static Future<String?> _saveFile(String fileName, Uint8List bytes) async {
    // web: normal browser download
    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: fileName.replaceAll('.xlsx', ''),
        bytes: bytes,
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

  // Only plain item data crosses the isolate boundary. No UI or plugin calls.
  static Uint8List _encodeStock((List<StockLine>, String, String) job) {
    final (lines, period, headerHex) = job;
    final single = lines.length == 1;
    final keys = <String>{};
    var total = 0;
    for (final line in lines) {
      keys.addAll(line.item.data.keys);
      total += line.stock;
    }
    keys.removeAll(const [
      'id',
      'Name',
      'name',
      'Stock',
      'Quantity',
      'Item Code',
    ]);
    const preferred = ['COLOR', 'Length', 'UOM Code', 'SW'];
    final properties = [
      for (final key in preferred)
        if (keys.remove(key)) key,
      ...(keys.toList()..sort()),
    ];
    xl.CellValue? cell(Object? value) {
      if (value == null || value == '') return null;
      if (value is int) return xl.IntCellValue(value);
      if (value is num) return xl.DoubleCellValue(value.toDouble());
      return xl.TextCellValue(value.toString());
    }

    Iterable<List<xl.CellValue?>> stockRows() sync* {
      for (final line in lines) {
        final item = line.item;
        yield [
          if (!single) ...[cell(item.data['id']), xl.TextCellValue(item.code)],
          for (final key in properties) cell(item.data[key]),
          xl.IntCellValue(line.stock),
        ];
      }
    }

    return _encodeBook(
      headerHex: headerHex,
      headers: [
        if (!single) ...['Item ID', 'Item Code'],
        ...properties,
        'Stock',
      ],
      rows: stockRows(),
      wideColumns: single ? const {0, 1} : const {1},
      summary: [
        single
            ? 'Stock report • Item ${lines.first.item.code}'
            : 'Stock report',
        period,
        'Stock rows  ${lines.length}     Total stock  $total',
      ],
    );
  }

  static Future<bool> exportStockAndNotify({
    required BuildContext context,
    required List<StockLine> lines,
    required String fileName,
    required String period,
  }) => _saveAndNotify(
    context: context,
    fileName: fileName,
    build: (hex) => compute(_encodeStock, (lines, period, hex)),
  );

  static Future<bool> exportAndNotify({
    required BuildContext context,
    required List<ReportLine> lines,
    required String fileName,
    required String period,
  }) {
    final groups = <int, String>{};
    final rows = <List<xl.CellValue?>>[];
    int incoming = 0, outgoing = 0;
    String? previous;
    xl.CellValue? number(int? value) =>
        value == null ? null : xl.IntCellValue(value);
    for (final line in lines) {
      if (previous != line.code) {
        previous = line.code;
        groups[rows.length] = 'Item • ${line.code}';
      }
      incoming += line.incoming ?? 0;
      outgoing += line.outgoing ?? 0;

      rows.add([
        xl.TextCellValue(fmtIsoDate(line.date)),
        number(line.incoming),
        number(line.outgoing),
        xl.TextCellValue(line.type),
        number(line.stock),
      ]);
    }
    const title = 'Transaction report';
    return _saveAndNotify(
      context: context,
      fileName: fileName,
      build: (hex) async => _encodeBook(
        headerHex: hex,
        headers: columns,
        rows: rows,
        wideColumns: const {3},
        groups: groups.length > 1 ? groups : const {},
        summary: [
          groups.length == 1 ? '$title • Item ${lines.first.code}' : title,
          period,
          'Items  ${groups.length}     Transactions  ${lines.length}     IN  $incoming     OUT  $outgoing',
        ],
      ),
    );
  }

  /// Builds the file, then shows the app's toast: "[file name] saved" with
  /// an OPEN button (or "Export failed" if something went wrong).
  static Future<bool> _saveAndNotify({
    required BuildContext context,
    required String fileName,
    required Future<Uint8List> Function(String) build,
  }) async {
    try {
      final headerHex =
          '#${(AppTheme.green800.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      final bytes = await build(headerHex);
      final path = await _saveFile(fileName, bytes);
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
