// =====================================================================
// ARAL · QR label generator (run ONCE for the items already in Firebase)
// =====================================================================
//
// WHAT IT DOES
//   Reads the `items` export (JSON from the Firebase console) and makes
//   PDF files of QR labels, ready to print and stick in the warehouse.
//   The QR holds ONLY "ITM-<id>". Two label designs:
//     A4 sheet (70 × 67.7 mm):   [  QR  ]      Thermal (50 × 30 mm):  [QR] ITM-1201
//                                ITM-1201                                  2MFMF-BT128
//                                2MFMF-BT128                               6.3 m · MF
//
// HOW TO RUN (from the project folder, in the terminal):
//   dart run tool/generate_labels.dart <items-export.json> [options]
//
//   Examples:
//     Pilot (first 20 items, light cut lines for plain paper):
//       dart run tool/generate_labels.dart ../items.json --to 20 --guides
//     Everything, A4 sticker sheets (12 per sheet), batches of 480:
//       dart run tool/generate_labels.dart ../items.json
//     A thermal label printer (one 50 × 30 mm label per page):
//       dart run tool/generate_labels.dart ../items.json --size thermal
//
//   Options:
//     --size a4 | thermal   label format (default: a4)
//     --from N  --to N      only items with id N..N (default: all)
//     --batch N             labels per PDF file (default: 480 for a4 =
//                           exactly 40 full sheets, 500 for thermal)
//     --guides              draw thin grey lines around each label
//                           (useful when testing on plain paper)
//     --out FOLDER          where to save the PDFs (default: labels)
//
// WHY A SCRIPT AND NOT A PAGE
//   The existing items get their labels ONCE. A whole admin page for a
//   one-time job is too much. (Reprinting a few damaged labels will live
//   in the future Import items feature.)
//
// PRIVACY
//   Keep the export file OUTSIDE the project folder (e.g. ../items.json)
//   and never commit it or the PDFs. /labels/ is in .gitignore.
// =====================================================================

import 'dart:convert'; // jsonDecode
import 'dart:io'; // File, Directory, exit

// The SAME helpers the app uses → the label text can never differ from
// what the scanner expects ("ITM-1201", "6.3 m").
import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
// pdf = a pure-Dart package to build PDF files (also has a QR generator).
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// ---------------------------------------------------------------------
// Label formats. `mm` comes from PdfPageFormat (1 mm in PDF points).
// ---------------------------------------------------------------------
class LabelFormat {
  const LabelFormat({
    required this.name,
    required this.page,
    required this.labelW,
    required this.labelH,
    required this.columns,
    required this.rows,
    required this.qrSize,
    required this.padding,
    required this.defaultBatch,
  });

  final String name;
  final PdfPageFormat page; // the paper
  final double labelW, labelH; // one label, in points
  final int columns, rows; // labels per page = columns × rows
  final double qrSize; // the QR square, in points (≥ 25 mm)
  final double padding; // white space inside each label
  final int defaultBatch;

  int get perPage => columns * rows;
}

const double mm = PdfPageFormat.mm;

/// A4 sticker sheet (Sorex 070067): 3 × 4 = 12 labels of 70 × 67.7 mm.
/// The sheet has no side margin (3 × 70 = 210 mm = A4 width). Vertically
/// 4 × 67.7 = 270.8 mm of 297 mm → about 13 mm of free paper at the top and at
/// the bottom (the bottom is 0.2 mm smaller: a tiny spare so the 4th row never
/// jumps to a new page).
final a4 = LabelFormat(
  name: 'a4',
  page: PdfPageFormat.a4.copyWith(
    marginLeft: 0,
    marginRight: 0,
    marginTop: 13.1 * mm,
    marginBottom: 12.9 * mm,
  ),
  // 69.99 and not 70: 3 × 70 mm is exactly the paper width and floating-point
  // rounding made the 3rd label wrap to the next row. 0.01 mm is invisible.
  labelW: 69.99 * mm,
  labelH: 67.7 * mm,
  columns: 3,
  rows: 4,
  qrSize: 50 * mm, // a big QR: easy to scan from far away
  padding: 3.5 * mm,
  defaultBatch: 480, // 40 full sheets
);

/// Thermal printer roll: one 50 × 30 mm label per PDF page.
const thermal = LabelFormat(
  name: 'thermal',
  page: PdfPageFormat(50 * mm, 30 * mm, marginAll: 0),
  labelW: 50 * mm,
  labelH: 30 * mm,
  columns: 1,
  rows: 1,
  qrSize: 25 * mm,
  padding: 2.5 * mm,
  defaultBatch: 500,
);

// ---------------------------------------------------------------------
// main: read arguments → read items → make the PDF batches
// ---------------------------------------------------------------------
Future<void> main(List<String> args) async {
  if (args.isEmpty || args.first.startsWith('--')) {
    stderr.writeln(
      'Usage: dart run tool/generate_labels.dart <items-export.json> '
      '[--size a4|thermal] [--from N] [--to N] [--batch N] [--guides] '
      '[--out FOLDER]',
    );
    exit(64); // 64 = "wrong usage" (a common exit code)
  }

  final inputPath = args.first;
  final size = _option(args, '--size') ?? 'a4';
  final format = size == 'thermal' ? thermal : a4;
  final from = int.tryParse(_option(args, '--from') ?? '');
  final to = int.tryParse(_option(args, '--to') ?? '');
  final batch =
      int.tryParse(_option(args, '--batch') ?? '') ?? format.defaultBatch;
  final guides = args.contains('--guides');
  final outDir = Directory(_option(args, '--out') ?? 'labels');

  // ---- 1) read the export ----
  final file = File(inputPath);
  if (!file.existsSync()) {
    stderr.writeln('File not found: $inputPath');
    exit(66); // 66 = "input missing"
  }
  final items = _readItems(await file.readAsString());

  // ---- 2) keep the asked id range, sorted by id ----
  final selected =
      items.where((r) {
          final id = r.id!;
          return (from == null || id >= from) && (to == null || id <= to);
        }).toList()
        // `..sort` (cascade) sorts the list and keeps it in `selected`
        ..sort((a, b) => a.id!.compareTo(b.id!));

  if (selected.isEmpty) {
    stderr.writeln('No items in that range.');
    exit(1);
  }

  // ---- 3) make one PDF per batch ----
  outDir.createSync(recursive: true);
  for (var start = 0; start < selected.length; start += batch) {
    // sublist(start, end) = the items of THIS batch
    final end = (start + batch).clamp(0, selected.length);
    final part = selected.sublist(start, end);
    final name =
        'labels_${format.name}_${_pad(part.first.id!)}-${_pad(part.last.id!)}.pdf';
    final bytes = await _buildPdf(part, format, guides: guides);
    await File('${outDir.path}/$name').writeAsBytes(bytes);
    final pages = (part.length / format.perPage).ceil();
    stdout.writeln('✔ $name  (${part.length} labels, $pages pages)');
  }
  stdout.writeln(
    'Done: ${selected.length} labels → ${outDir.path}/  '
    '(format: ${format.name}, ${format.perPage} per page)',
  );
}

/// Reads `--name value` from the arguments (null if missing).
String? _option(List<String> args, String name) {
  final i = args.indexOf(name);
  return (i >= 0 && i + 1 < args.length) ? args[i + 1] : null;
}

/// 7 → "0007" (so the files sort in the right order: 0001, 0481, 0961…)
String _pad(int n) => n.toString().padLeft(4, '0');

/// The Firebase export is a LIST when the keys are 0, 1, 2… (with null
/// where a row was deleted) or a MAP otherwise. Same rule as the app's
/// ItemsRepository.loadAll(). Rows without an id are skipped.
List<ItemRow> _readItems(String text) {
  final raw = jsonDecode(text);
  final rows = <ItemRow>[];
  void add(String key, Object? value) {
    if (value is Map) {
      final row = ItemRow(key: key, data: Map<String, dynamic>.from(value));
      if (row.id != null) rows.add(row);
    }
  }

  if (raw is List) {
    for (var i = 0; i < raw.length; i++) {
      add('$i', raw[i]);
    }
  } else if (raw is Map) {
    raw.forEach((k, v) => add('$k', v));
  }
  return rows;
}

/// Builds ONE PDF with the given items, [format.perPage] labels per page.
Future<List<int>> _buildPdf(
  List<ItemRow> items,
  LabelFormat format, {
  required bool guides,
}) async {
  final doc = pw.Document(title: 'ARAL QR labels', author: 'ARAL Inventory');

  for (var p = 0; p < items.length; p += format.perPage) {
    final pageItems = items.sublist(
      p,
      (p + format.perPage).clamp(0, items.length),
    );
    doc.addPage(
      pw.Page(
        pageFormat: format.page,
        build: (_) => pw.Wrap(
          // Wrap = put labels left→right, then go to the next row
          children: [
            for (final item in pageItems) _label(item, format, guides),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

/// ONE label. The shape decides the design (see the top of the file).
pw.Widget _label(ItemRow item, LabelFormat f, bool guides) {
  final id = item.id!;
  final isThermal = f == thermal;

  // The QR: ONLY "ITM-<id>", error correction H (30%), black on white.
  // drawText: false → no text inside the QR image itself.
  final qr = pw.BarcodeWidget(
    barcode: pw.Barcode.qrCode(
      errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
    ),
    data: productLabel(id),
    width: f.qrSize,
    height: f.qrSize,
    drawText: false,
  );

  return pw.Container(
    width: f.labelW,
    height: f.labelH,
    // A4: 3 mm on top, 2 mm at the bottom, so the QR + two text lines fit in
    // 67.7 mm with a safe spare.
    padding: isThermal
        ? pw.EdgeInsets.all(f.padding)
        : pw.EdgeInsets.fromLTRB(f.padding, 3 * mm, f.padding, 2 * mm),
    alignment: isThermal ? null : pw.Alignment.topCenter, // centred column
    decoration: guides
        ? pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400, width: 0.3),
          )
        : null,
    child: isThermal ? _sideBySide(item, qr) : _stacked(item, qr),
  );
}

/// A4 label: QR on top, then the ITM code (bold) and the item code.
pw.Widget _stacked(ItemRow item, pw.Widget qr) {
  return pw.Column(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      qr,
      pw.SizedBox(height: 1 * mm),
      // FittedBox(scaleDown): a long code shrinks to fit instead of being cut.
      pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        child: pw.Text(
          productLabel(item.id!), // "ITM-1201"
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
      ),
      pw.SizedBox(height: 0.4 * mm),
      pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        child: pw.Text(
          item.code, // "2MFMF-BT128"
          style: const pw.TextStyle(fontSize: 9.5),
        ),
      ),
    ],
  );
}

/// Thermal label: QR on the left, three lines of text on the right.
pw.Widget _sideBySide(ItemRow item, pw.Widget qr) {
  final finish = item.color.trim(); // e.g. "MF" (9016 prints as "9016")
  final second = [
    lengthText(item.length),
    if (finish.isNotEmpty) finish,
  ].join(' · ');

  return pw.Row(
    children: [
      qr,
      pw.SizedBox(width: 2.5 * mm),
      // Expanded + FittedBox(scaleDown): a long item code shrinks to fit
      // instead of being cut off.
      pw.Expanded(
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              child: pw.Text(
                productLabel(item.id!),
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 1.5 * mm),
            pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              child: pw.Text(
                item.code,
                style: const pw.TextStyle(fontSize: 7.5),
              ),
            ),
            pw.SizedBox(height: 0.8 * mm),
            pw.Text(second, style: const pw.TextStyle(fontSize: 7.5)),
          ],
        ),
      ),
    ],
  );
}