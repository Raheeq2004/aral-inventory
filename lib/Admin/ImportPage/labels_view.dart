import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 6: the QR labels screen (the 4th step of the flow).
//   • a preview of the first 6 stickers (REAL QR codes)
//   • label size: A4 sheet / thermal sticker
//   • cut guides switch (A4 only)
// The export buttons (PDF / Excel) live in the page's bottom bar, because
// the bottom bar belongs to the page, not to one screen.
// ─────────────────────────────────────────────────────────────────────────
class LabelsView extends StatelessWidget {
  const LabelsView({super.key});

  /// How many stickers we draw as a preview.
  static const int _previewCount = 6;

  @override
  Widget build(BuildContext context) {
    // watch = rebuild when the size / guides change.
    final p = context.watch<ImportProvider>();
    final items = p.labelItems;
    final isA4 = p.labelSize == LabelSize.a4;
    final shown = items.take(_previewCount).toList();

    // "IDs 1201 to 1245" (or a single id).
    final range = items.isEmpty
        ? ''
        : items.first.id == items.last.id
        ? 'ID ${items.first.id}'
        : 'IDs ${items.first.id} to ${items.last.id}';
    final subtitle = p.labelSource == LabelSource.newItems
        ? '${p.labelCount} new items · $range'
        : 'Existing items · $range';

    final sheetInfo = isA4
        ? '${p.labelCount} labels on ${p.sheetCount} '
              '${p.sheetCount == 1 ? 'sheet' : 'sheets'} (24 per sheet)'
        : '${p.labelCount} labels, one per sticker';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'QR labels ready',
          style: TextStyle(
            fontSize: 22,
            height: 28 / 22,
            fontWeight: FontWeight.w500,
            color: AppTheme.textColorPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 14,
            height: 20 / 14,
            color: AppTheme.textColorSecondary,
          ),
        ),
        const SizedBox(height: 16),

        // ── preview grid: 2 columns, each cell has the sticker's real shape.
        // childAspectRatio = width / height, so A4 is 70:37, thermal 50:30.
        GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: isA4 ? 70 / 37 : 50 / 30,
          shrinkWrap: true, // the grid is only as tall as its cells…
          physics: const NeverScrollableScrollPhysics(), // …the ListView scrolls
          children: [for (final item in shown) _LabelPreview(item: item)],
        ),
        const SizedBox(height: 10),
        Text(
          'Showing ${shown.length} of ${items.length} labels',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            color: AppTheme.textColorSecondary,
          ),
        ),
        const SizedBox(height: 16),

        // ── print settings card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Label size',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _SizeButton(
                    title: 'A4 sheet',
                    subtitle: '70 × 37 mm',
                    selected: isA4,
                    onTap: () => context.read<ImportProvider>().setLabelSize(
                      LabelSize.a4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SizeButton(
                    title: 'Thermal',
                    subtitle: '50 × 30 mm',
                    selected: !isA4,
                    onTap: () => context.read<ImportProvider>().setLabelSize(
                      LabelSize.thermal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(sheetInfo, style: const TextStyle(fontSize: 14)),

              // Cut guides only make sense on an A4 sheet (many labels per page).
              if (isA4) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppTheme.borderColor),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Cut guides', style: TextStyle(fontSize: 14)),
                          Text(
                            'Thin lines to cut along',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textColorSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: p.cutGuides,
                      onChanged: (_) =>
                          context.read<ImportProvider>().toggleCutGuides(),
                      // WidgetStateProperty = "a value that depends on the
                      // widget's state" (here: switched on or off).
                      thumbColor: const WidgetStatePropertyAll(Colors.white),
                      trackColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? AppTheme.primaryColor
                            : AppTheme.greyColor,
                      ),
                      trackOutlineColor: const WidgetStatePropertyAll(
                        Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── the printing tip
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 18,
              color: AppTheme.textColorSecondary,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Print at 100% (Actual size), not Fit to page, '
                'so every QR keeps its size.',
                style: TextStyle(
                  fontSize: 13,
                  height: 18 / 13,
                  color: AppTheme.textColorSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// One sticker in the preview: white card, QR on the left, text on the right.
// (A sticker is always white, even if the app theme changes.)
// ─────────────────────────────────────────────────────────────────────────
class _LabelPreview extends StatelessWidget {
  const _LabelPreview({required this.item});

  final LabelItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      clipBehavior: Clip.hardEdge, // a long code can never leave the card
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          // AspectRatio(1) = a square as tall as the card allows.
          AspectRatio(
            aspectRatio: 1,
            child: CustomPaint(painter: _QrPainter(item.qrText)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.qrText, // "ITM-1201"
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0B0F14),
                  ),
                ),
                Text(
                  item.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF0B0F14)),
                ),
                Text(
                  item.lengthAndColor, // "6 m · MF"
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF4A5260)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Draws the REAL QR code. The `pdf` package can turn a text into a list of
// black squares ("BarcodeBar": left, top, width, height). The PDF uses these
// squares, and here we paint the same squares on the screen.
// ─────────────────────────────────────────────────────────────────────────
class _QrPainter extends CustomPainter {
  const _QrPainter(this.data);

  final String data;

  @override
  void paint(Canvas canvas, Size size) {
    // Same settings as the PDF: error correction H (30%).
    final qr = pw.Barcode.qrCode(
      errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
    );
    final ink = Paint()..color = const Color(0xFF0B0F14);

    for (final e in qr.make(data, width: size.width, height: size.height)) {
      if (e is pw.BarcodeBar && e.black) {
        canvas.drawRect(Rect.fromLTWH(e.left, e.top, e.width, e.height), ink);
      }
    }
  }

  // Only draw again if the text changed.
  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}

// ─────────────────────────────────────────────────────────────────────────
// One of the two size buttons (A4 / Thermal). Selected = blue outline + tint.
// ─────────────────────────────────────────────────────────────────────────
class _SizeButton extends StatelessWidget {
  const _SizeButton({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
        width: selected ? 2 : 1,
      ),
    );
    return Expanded(
      child: Material(
        color: selected ? AppTheme.primaryContainer : AppTheme.surfaceColor,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: selected
                        ? AppTheme.onPrimaryContainer
                        : AppTheme.textColorPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: selected
                        ? AppTheme.onPrimaryContainer
                        : AppTheme.textColorSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}