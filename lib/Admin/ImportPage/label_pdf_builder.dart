import 'dart:isolate';
import 'dart:typed_data';

import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// ─────────────────────────────────────────────────────────────────────────
// STEP 5a: builds the label PDF INSIDE the app.
// Same design as tool/generate_labels.dart (the script we already tested).
// The QR holds ONLY "ITM-<id>". One design, for the A4 sticker sheet
// (Sorex 070067, 70 × 67.7 mm, 12 labels per sheet):
//
//        [   QR   ]
//        ITM-1201
//        2MFMF-BT128
//
// The label has no length / finish line: the manager asked for a bigger QR.
// This file uses no Flutter widgets, only the `pdf` package.
// ─────────────────────────────────────────────────────────────────────────

const double _mm = PdfPageFormat.mm; // 1 mm in PDF points

/// A label format = the paper + how the labels are laid out on it.
class LabelFormat {
  const LabelFormat._({
    required this.name,
    required this.page,
    required this.labelW,
    required this.labelH,
    required this.columns,
    required this.rows,
    required this.qrSize,
    required this.padding,
  });

  final String name;
  final PdfPageFormat page; // the paper
  final double labelW, labelH; // one label, in points
  final int columns, rows; // labels per page = columns × rows
  final double qrSize; // the QR square (≥ 25 mm so it scans easily)
  final double padding; // white space inside each label

  int get perPage => columns * rows;

  /// A4 sticker sheet (Sorex 070067): 3 × 4 = 12 labels of 70 × 67.7 mm.
  /// 3 × 70 = 210 mm = the whole width, so there is no side margin. Vertically
  /// 4 × 67.7 = 270.8 mm of 297 mm, so about 13 mm of free paper is left at the
  /// top and the same at the bottom. (The bottom margin is 0.2 mm smaller than
  /// the top on purpose: a tiny spare so the 4th row never jumps to a new page.)
  static final LabelFormat a4 = LabelFormat._(
    name: 'a4',
    page: PdfPageFormat.a4.copyWith(
      marginLeft: 0,
      marginRight: 0,
      marginTop: 13.1 * _mm,
      marginBottom: 12.9 * _mm,
    ),
    // 69.99 and not 70: 3 × 70 mm is EXACTLY the paper width, and in computer
    // arithmetic it comes out a hair too wide (by 0.0000000000002 pt), so the
    // third label of every row was pushed to the next row (only 2 per row).
    // 0.01 mm less per label is invisible, and it gives the row a tiny spare.
    labelW: 69.99 * _mm,
    labelH: 67.7 * _mm,
    columns: 3,
    rows: 4,
    qrSize: 50 * _mm, // a big QR: easy to scan from far away
    padding: 3.5 * _mm,
  );
}

class LabelPdfBuilder {
  const LabelPdfBuilder._();

  /// Builds the PDF and returns its bytes.
  ///
  /// `Isolate.run` runs the heavy work on ANOTHER thread (an "isolate"), so
  /// the screen keeps moving while a PDF with hundreds of labels is built.
  /// The items and the format are copied to that thread (they are plain data).
  /// In a browser (kIsWeb) isolates don't exist, so the work runs right here.
  static Future<Uint8List> build(
    List<QrLabel> items,
    LabelFormat format, {
    bool guides = false,
  }) {
    if (kIsWeb) return _buildPdf(items, format, guides); // browser: same thread
    return Isolate.run(() => _buildPdf(items, format, guides)); // phone
  }

  /// "ARAL_labels_a4_1201-1245.pdf"
  static String fileName(List<LabelItem> items, LabelFormat format) {
    if (items.isEmpty) return 'ARAL_labels_${format.name}.pdf';
    final first = items.first.id;
    final last = items.last.id;
    final range = first == last ? '$first' : '$first-$last';
    return 'ARAL_labels_${format.name}_$range.pdf';
  }

  static Future<Uint8List> _buildPdf(
    List<QrLabel> items,
    LabelFormat format,
    bool guides,
  ) async {
    final doc = pw.Document(title: 'ARAL QR labels', author: 'ARAL Inventory');

    for (var p = 0; p < items.length; p += format.perPage) {
      final pageItems = items.sublist(
        p,
        (p + format.perPage).clamp(0, items.length),
      );
      doc.addPage(
        pw.Page(
          pageFormat: format.page,
          // Wrap = put labels left → right, then go to the next row.
          build: (_) => pw.Wrap(
            children: [
              for (final item in pageItems) _label(item, format, guides),
            ],
          ),
        ),
      );
    }
    return doc.save();
  }

  /// ONE label (design: see the top of the file).
  static pw.Widget _label(QrLabel item, LabelFormat f, bool guides) {
    // The QR: ONLY "ITM-<id>", error correction H (30%), black on white.
    // drawText: false → no text inside the QR image itself.
    final qr = pw.BarcodeWidget(
      barcode: pw.Barcode.qrCode(
        errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
      ),
      data: item.qrText,
      width: f.qrSize,
      height: f.qrSize,
      drawText: false,
    );

    return pw.Container(
      width: f.labelW,
      height: f.labelH,
      // A little more room on top (3 mm) than at the bottom (2 mm), so the
      // QR + two text lines fit in 67.7 mm with a safe spare.
      padding: pw.EdgeInsets.fromLTRB(f.padding, 3 * _mm, f.padding, 2 * _mm),
      alignment: pw.Alignment.topCenter, // centred column
      decoration: guides
          ? pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400, width: 0.3),
            )
          : null,
      child: _stacked(item, qr),
    );
  }

  /// QR on top, then the text of the QR (bold) and the caption.
  static pw.Widget _stacked(QrLabel item, pw.Widget qr) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        qr,
        pw.SizedBox(height: 1 * _mm),
        // FittedBox(scaleDown): a long code shrinks to fit instead of being cut.
        pw.FittedBox(
          fit: pw.BoxFit.scaleDown,
          child: pw.Text(
            item.qrText, // "ITM-1201"
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.SizedBox(height: 0.4 * _mm),
        pw.FittedBox(
          fit: pw.BoxFit.scaleDown,
          child: pw.Text(
            item.caption, // "2MFMF-BT128" (item) or "WH1 · A1 · 01" (shelf)
            style: const pw.TextStyle(fontSize: 9.5),
          ),
        ),
      ],
    );
  }
}