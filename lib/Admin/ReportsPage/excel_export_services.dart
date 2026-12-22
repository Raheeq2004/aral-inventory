import 'dart:io';
import 'dart:typed_data';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/Models/transaction_types.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/SharedComponents/formatters.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'location_tree.dart';
import 'report_filters.dart' show finishOf;

class StockLine {
  final ItemRow item;
  final int stock;
  final String location;
  const StockLine(this.item, this.stock, this.location);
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

class ReportLine {
  const ReportLine(
    this.code,
    this.type,
    this.date,
    this.length,
    this.incoming,
    this.outgoing,
    this.stock, {
    this.opening = false,
  });
  final bool opening;
  final String code, type;
  final DateTime date;
  final double length;
  final int incoming, outgoing;
  final int? stock;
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

  static const columns = ['Date', 'Type', 'Length', 'IN', 'OUT', 'Stock'];
  static const stockColumns = [
    'Item Code',
    'UOM Code',
    'Finish',
    'Length',
    'Stock',
    'SW',
    'Total Weight',
    'Location',
  ];

  static List<ReportLine> movements(
    ItemIndex index,
    List<TransactionModel> history,
    List<TransactionModel> visible,
    DateTime from,
  ) {
    if (visible.isEmpty) return [];
    final start = DateTime(from.year, from.month, from.day);
    // Undo every movement from today back to the start of the first day.
    // Include hidden movements and those after the end of the filter.
    final wanted = Set<TransactionModel>.identity()..addAll(visible);
    final balances = <String, int>{};
    final after = Map<TransactionModel, int>.identity();
    final ordered =
        history.where((tx) => !tx.timestamp.isBefore(start)).toList()
          ..sort((a, b) {
            final time = b.timestamp.compareTo(a.timestamp);
            return time != 0 ? time : b.numericId.compareTo(a.numericId);
          });
    for (final tx in ordered) {
      final item = index.forTx(tx);
      if (item == null) continue;
      final balance = balances[item.key] ?? item.quantity;
      if (wanted.contains(tx)) after[tx] = balance;
      balances[item.key] = balance - tx.stockEffect;
    }
    final result = <ReportLine>[];
    final opened = <String>{};
    for (final tx in index.ordered(visible)) {
      final item = index.forTx(tx);
      final code = index.codeOf(tx);
      final length = item?.length ?? tx.length;
      final key = item?.key ?? 'unknown:${tx.itemId}:$code:$length';
      if (opened.add(key)) {
        result.add(
          ReportLine(
            code,
            'O.B',
            start,
            length,
            0,
            0,
            balances[key],
            opening: true,
          ),
        );
      }
      final direction = tx.direction.toUpperCase();
      final label = typeDisplay(tx.type, direction);
      result.add(
        ReportLine(
          code,
          label,
          tx.timestamp.toLocal(),
          length,
          direction == 'IN' ? tx.quantity.abs() : 0,
          direction == 'OUT' ? tx.quantity.abs() : 0,
          after[tx],
        ),
      );
    }
    return result;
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

    final movedAfter = <String, int>{};
    // The catalogue holds one total per item. Attribute only movements with
    // known locations to shelves. Reconcile the remainder exactly once.
    final byItem = <String, Map<String, int>>{};
    for (final tx in transactions) {
      final item = lookup.forTx(tx);
      if (item == null) continue;
      final key = item.key;
      if (!tx.timestamp.isBefore(endExclusive)) {
        movedAfter[key] = (movedAfter[key] ?? 0) + tx.stockEffect;
        continue;
      }
      final location = tx.locationCode.trim().toUpperCase();
      if (location.isEmpty) continue;
      final bins = byItem.putIfAbsent(key, () => <String, int>{});
      bins[location] = (bins[location] ?? 0) + tx.stockEffect;
    }
    final lines = <StockLine>[];
    for (final item in items) {
      var remainder = item.quantity - (movedAfter[item.key] ?? 0);
      final before = lines.length;
      final bins = byItem[item.key];
      if (bins != null) {
        for (final entry in bins.entries) {
          if (entry.value == 0) continue;
          lines.add(StockLine(item, entry.value, entry.key));
          remainder -= entry.value;
        }
      }
      // Keep zero-stock catalogue items, but omit empty historical shelves.
      if (remainder != 0 || lines.length == before) {
        lines.add(
          StockLine(item, remainder, remainder == 0 ? '—' : 'Unlocated'),
        );
      }
    }
    lines.sort((a, b) {
      final code = a.item.code.compareTo(b.item.code);
      if (code != 0) return code;
      final length = a.item.length.compareTo(b.item.length);
      if (length != 0) return length;
      final item = a.item.key.compareTo(b.item.key);
      if (item != 0) return item;
      if (a.location == 'Unlocated') {
        return b.location == 'Unlocated' ? 0 : 1;
      }
      if (b.location == 'Unlocated') return -1;
      return naturalCompare(a.location, b.location);
    });
    return lines;
  }

  // building the file

  static Uint8List _encodeBook(
    List<String> headers,
    List<double> widths,
    Iterable<List<Object?>> rows, {
    required List<String> summary,
    Map<int, String> groups = const {},
    bool ledger = false,
  }) {
    final book = xl.Excel.createExcel();
    final sheet = book['Sheet1'];
    xl.ExcelColor ink(String hex) => xl.ExcelColor.fromHexString(hex);
    xl.CellStyle style(
      String bg,
      String fg, {
      bool bold = false,
      bool date = false,
      int size = 11,
      bool left = false,
    }) => xl.CellStyle(
      fontFamily: 'Calibri',
      fontSize: size,
      bold: bold,
      backgroundColorHex: ink(bg),
      fontColorHex: ink(fg),
      horizontalAlign: left
          ? xl.HorizontalAlign.Left
          : xl.HorizontalAlign.Center,
      verticalAlign: xl.VerticalAlign.Center,
      numberFormat: date
          ? const xl.CustomDateTimeNumFormat(formatCode: 'dd/mm/yyyy')
          : xl.NumFormat.standard_0,
    );
    final head = style('#116450', '#FFFFFF', bold: true);
    final title = style('#073E34', '#FFFFFF', bold: true, size: 15, left: true);
    final sub = style('#E1F1EC', '#174F44', bold: true, left: true);
    final period = style('#F0F7F5', '#355C53', left: true);
    final group = style('#C6E5DC', '#083F35', bold: true, size: 12, left: true);
    final fills = ['#FFFFFF', '#F3F7F8', '#FEF1D7'];
    final body = [for (final bg in fills) style(bg, '#243E48')];
    final dates = [for (final bg in fills) style(bg, '#243E48', date: true)];
    final stock = [
      for (final bg in ['#E7F5F0', '#DDF0E9', '#FCE9C1'])
        style(bg, '#074F40', bold: true),
    ];
    final incoming = [for (final bg in fills) style(bg, '#006548', bold: true)];
    final outgoing = [for (final bg in fills) style(bg, '#A43428', bold: true)];
    final openingLabel = style(fills.last, '#774913', bold: true);
    for (var i = 0; i < widths.length; i++) {
      sheet.setColumnWidth(i, widths[i]);
    }
    var row = 0;
    void banner(String text, xl.CellStyle style) {
      final first = xl.CellIndex.indexByColumnRow(
        columnIndex: 0,
        rowIndex: row,
      );
      sheet.merge(
        first,
        xl.CellIndex.indexByColumnRow(
          columnIndex: headers.length - 1,
          rowIndex: row,
        ),
      );
      sheet.cell(first)
        ..value = xl.TextCellValue("  $text")
        ..cellStyle = style;
      sheet.setRowHeight(row, row == 0 ? 34 : 24);
      row++;
    }

    for (final line in summary) {
      banner(
        line,
        row == 0
            ? title
            : row == 1
            ? period
            : sub,
      );
    }

    var stripe = 0;
    void write(List<Object?> values) {
      final header = row == summary.length;
      final opening = ledger && values[1] == 'O.B';
      if (opening) stripe = 0;
      final band = opening ? 2 : stripe % 2;
      if (!header && !opening) stripe++;
      sheet.setRowHeight(
        row,
        header
            ? 26
            : opening
            ? 23
            : 20,
      );
      for (var i = 0; i < values.length; i++) {
        final value = values[i];
        final cell = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: row),
        );
        cell.value = switch (value) {
          null => null,
          final int v => xl.IntCellValue(v),
          final num v => xl.DoubleCellValue(v.toDouble()),
          final DateTime v => xl.DateCellValue.fromDateTime(v),
          _ => xl.TextCellValue(value.toString()),
        };
        cell.cellStyle = header
            ? head
            : headers[i] == 'Stock'
            ? stock[band]
            : value is DateTime
            ? dates[band]
            : opening && i == 1
            ? openingLabel
            : headers[i] == 'IN' && value != 0
            ? incoming[band]
            : headers[i] == 'OUT' && value != 0
            ? outgoing[band]
            : body[band];
      }
      row++;
    }

    write(headers);
    var i = 0;
    for (final values in rows) {
      final label = groups[i++];
      if (label != null) banner(label, group);
      write(values);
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

  static List<Object?> stockValues(StockLine line) {
    final item = line.item;
    final data = item.data;
    final finish = finishOf(item.code);
    final weight = data['SW'] == null || data['Length'] == null
        ? null
        : double.parse((line.stock * item.length * item.sw).toStringAsFixed(8));
    return [
      item.code,
      item.uomCode,
      finish == 'PC-OTHER'
          ? 'PC-OTHERS'
          : finish == '9016'
          ? 9016
          : finish,
      data['Length'],
      line.stock,
      data['SW'],
      weight,
      line.location,
    ];
  }

  static bool singleStockItem(List<StockLine> lines) =>
      lines.isNotEmpty &&
      lines.every((l) => l.item.key == lines.first.item.key);

  static List<String> stockSummary(List<StockLine> lines, String period) {
    final items = lines.map((l) => l.item.key).toSet().length;
    return [
      items == 1
          ? 'Stock report • Item ${lines.first.item.code}'
          : 'Stock report',
      period,
      'Items  $items     ',
      if (lines.any((l) => l.stock < 0))
        'Check negative rows against opening stock and movement history.',
    ];
  }

  static List<String> logSummary(List<ReportLine> lines, String period) {
    var items = 0, incoming = 0, outgoing = 0;
    for (final l in lines) {
      if (l.opening) {
        items++;
        continue;
      }
      incoming += l.incoming;
      outgoing += l.outgoing;
    }
    return [
      items == 1
          ? 'Transaction report • Item ${lines.first.code}'
          : 'Transaction report',
      period,
      'Items  $items     Transactions  ${lines.length - items}     IN  $incoming     OUT  $outgoing',
    ];
  }

  static Uint8List _encodeStock((List<StockLine>, List<String>) job) {
    final (lines, summary) = job;
    final skip = singleStockItem(lines) ? 1 : 0;
    return _encodeBook(
      stockColumns.sublist(skip),
      const <double>[23, 19, 15, 16, 12, 10, 18, 23].sublist(skip),
      lines.map((l) => stockValues(l).sublist(skip)),
      summary: summary,
    );
  }

  static Uint8List _encodeLog((List<ReportLine>, List<String>) job) {
    final (lines, summary) = job;
    final groups = <int, String>{
      for (var i = 0; i < lines.length; i++)
        if (lines[i].opening) i: 'Item • ${lines[i].code}',
    };
    return _encodeBook(
      columns,
      const [16, 26, 12, 11, 11, 14],
      lines.map(
        (l) => <Object?>[
          l.date,
          l.type,
          l.length,
          l.incoming,
          l.outgoing,
          l.stock,
        ],
      ),
      ledger: true,
      summary: summary,
      groups: groups.length > 1 ? groups : const {},
    );
  }

  static Future<bool> exportStockAndNotify({
    required BuildContext context,
    required List<StockLine> lines,
    required String fileName,
    required List<String> summary,
  }) => _saveAndNotify(
    context: context,
    fileName: fileName,
    build: () => compute(_encodeStock, (lines, summary)),
  );

  static Future<bool> exportAndNotify({
    required BuildContext context,
    required List<ReportLine> lines,
    required String fileName,
    required List<String> summary,
  }) => _saveAndNotify(
    context: context,
    fileName: fileName,
    build: () => compute(_encodeLog, (lines, summary)),
  );

  /// Builds the file, then shows the app's toast: "[file name] saved" with
  /// an OPEN button (or "Export failed" if something went wrong).
  static Future<bool> _saveAndNotify({
    required BuildContext context,
    required String fileName,
    required Future<Uint8List> Function() build,
  }) async {
    try {
      final bytes = await build();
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
