import 'dart:isolate';
import 'dart:typed_data';

import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// ─────────────────────────────────────────────────────────────────────────
// STEP 5a: builds the label PDF INSIDE the app.
// Same design as tool/generate_labels.dart (the script we already tested):
//   [QR]  ITM-1201          ← the QR holds ONLY "ITM-<id>"
//         2MFMF-BT128
//         6.3 m · MF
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

  /// A4 sticker sheet: 3 × 8 = 24 labels of 70 × 37 mm.
  static final LabelFormat a4 = LabelFormat._(
    name: 'a4',
    page: PdfPageFormat.a4.copyWith(
      marginLeft: 0,
      marginRight: 0,
      marginTop: 0.5 * _mm,
      marginBottom: 0.5 * _mm,
    ),
    labelW: 70 * _mm,
    labelH: 37 * _mm,
    columns: 3,
    rows: 8,
    qrSize: 27 * _mm,
    padding: 4 * _mm,
  );

  /// Thermal roll: one 50 × 30 mm label per PDF page.
  static final LabelFormat thermal = LabelFormat._(
    name: 'thermal',
    page: PdfPageFormat(50 * _mm, 30 * _mm, marginAll: 0),
    labelW: 50 * _mm,
    labelH: 30 * _mm,
    columns: 1,
    rows: 1,
    qrSize: 25 * _mm,
    padding: 2.5 * _mm,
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
    List<LabelItem> items,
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
    List<LabelItem> items,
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

  /// ONE label: QR on the left, text on the right.
  static pw.Widget _label(LabelItem item, LabelFormat f, bool guides) {
    final isThermal = f.name == 'thermal';

    return pw.Container(
      width: f.labelW,
      height: f.labelH,
      padding: pw.EdgeInsets.all(f.padding),
      decoration: guides
          ? pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400, width: 0.3),
            )
          : null,
      child: pw.Row(
        children: [
          // The QR: ONLY "ITM-<id>", error correction H (30%), black on white.
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(
              errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
            ),
            data: item.qrText,
            width: f.qrSize,
            height: f.qrSize,
            drawText: false,
            color: PdfColors.black,
          ),
          pw.SizedBox(width: 2.5 * _mm),
          // Expanded + FittedBox(scaleDown): a long code shrinks to fit
          // instead of being cut off.
          pw.Expanded(
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  child: pw.Text(
                    item.qrText,
                    style: pw.TextStyle(
                      fontSize: isThermal ? 11 : 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 1.5 * _mm),
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  child: pw.Text(
                    item.code,
                    style: pw.TextStyle(fontSize: isThermal ? 7.5 : 8.5),
                  ),
                ),
                pw.SizedBox(height: 0.8 * _mm),
                pw.Text(
                  item.lengthAndColor,
                  style: pw.TextStyle(fontSize: isThermal ? 7.5 : 8.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
