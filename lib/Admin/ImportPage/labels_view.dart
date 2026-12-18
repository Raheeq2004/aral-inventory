import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// The QR labels screen (the 3rd and last step of the flow).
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

    final TextTheme text = Theme.of(context).textTheme;

    // "ITM-1201 to ITM-1245": the codes printed on the stickers. The admin
    // never sees the database IDs, so we speak in sticker codes.
    final range = items.isEmpty
        ? ''
        : items.first.id == items.last.id
        ? items.first.qrText
        : '${items.first.qrText} to ${items.last.qrText}';
    final count = p.labelCount;
    // "40 new · 5 existing · ITM-1201 to ITM-1245"
    final added = p.labelNewCount;
    final old = p.labelExistingCount;
    String plural(int n) => n == 1 ? 'item' : 'items';
    final subtitle = switch (p.labelSource) {
      LabelSource.newItems =>
        old > 0
            ? '$added new · $old existing · $range'
            : '$added new ${plural(added)} · $range',
      _ => '$count ${plural(count)} · $range',
    };

    // Green note at the top: the items are saved already (this replaces the
    // old "Items added" screen). Only when something was really added.
    final addedNote = p.labelSource == LabelSource.newItems && added > 0
        ? '$added ${plural(added)} added to the system'
        : p.labelSource == LabelSource.existing
        ? 'Nothing was added: these items already exist'
        : null;

    final sheetInfo = isA4
        ? '$count labels on ${p.sheetCount} '
              '${p.sheetCount == 1 ? 'sheet' : 'sheets'} (12 per sheet)'
        : '$count labels, one per sticker';

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      children: [
        if (addedNote != null) ...[
          Container(
            padding: const EdgeInsets.all(AppTheme.spaceMd),
            decoration: const BoxDecoration(
              color: AppTheme.secondaryContainer,
              borderRadius: AppTheme.borderRadiusMd,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: AppTheme.iconMd,
                  color: AppTheme.onSecondaryContainer,
                ),
                const SizedBox(width: AppTheme.spaceMd),
                Expanded(
                  child: Text(
                    addedNote,
                    style: text.bodyMedium?.copyWith(
                      color: AppTheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.spaceLg),
        ],
        Text('QR labels ready', style: text.titleLarge),
        const SizedBox(height: AppTheme.spaceXs),
        Text(subtitle, style: text.bodyMedium),
        const SizedBox(height: AppTheme.spaceLg),

        // ── preview grid: 2 columns, each cell has the sticker's real shape.
        // childAspectRatio = width / height, so A4 is 70:67.7, thermal 50:30.
        GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: AppTheme.spaceSm,
          crossAxisSpacing: AppTheme.spaceSm,
          childAspectRatio: isA4 ? 70 / 67.7 : 50 / 30,
          shrinkWrap: true, // the grid is only as tall as its cells…
          physics:
              const NeverScrollableScrollPhysics(), // …the ListView scrolls
          children: [
            for (final item in shown) _LabelPreview(item: item, stacked: isA4),
          ],
        ),
        const SizedBox(height: AppTheme.spaceSm),
        Text(
          'Showing ${shown.length} of ${items.length} labels',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        const SizedBox(height: AppTheme.spaceLg),

        // ── print settings card
        ImportCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Label size', style: text.titleMedium),
              const SizedBox(height: AppTheme.spaceMd),
              Row(
                children: [
                  _SizeButton(
                    title: 'A4 sheet',
                    subtitle: '70 × 67.7 mm',
                    selected: isA4,
                    onTap: () => context.read<ImportProvider>().setLabelSize(
                      LabelSize.a4,
                    ),
                  ),
                  const SizedBox(width: AppTheme.spaceSm),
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
              const SizedBox(height: AppTheme.spaceMd),
              Text(
                sheetInfo,
                style: text.bodyMedium?.copyWith(
                  color: AppTheme.textColorPrimary,
                ),
              ),

              // Cut guides only make sense on an A4 sheet (many labels per page).
              if (isA4) ...[
                const SizedBox(height: AppTheme.spaceMd),
                const Divider(height: 1),
                const SizedBox(height: AppTheme.spaceSm),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Cut guides', style: text.bodyLarge),
                          Text(
                            'Thin lines to cut along',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: p.cutGuides,
                      onChanged: (_) =>
                          context.read<ImportProvider>().toggleCutGuides(),
                      // The only colour we set: the track is brand green when
                      // the switch is ON. Everything else is the Material
                      // default (white thumb, grey outline when OFF).
                      activeTrackColor: AppTheme.primaryColor,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTheme.spaceLg),

        // ── the printing tip
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline,
              size: AppTheme.iconMd,
              color: AppTheme.textColorSecondary,
            ),
            const SizedBox(width: AppTheme.spaceMd),
            Expanded(
              child: Text(
                'Print at 100% (Actual size), not Fit to page, '
                'so every QR keeps its size.',
                style: text.bodySmall,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// PRINT colours. A sticker is paper + black ink, whatever the app theme is,
// and the QR must stay pure dark on white to be scanned reliably. So these
// are NOT theme colours on purpose; they are named here so nobody "fixes"
// them by mistake.
// ─────────────────────────────────────────────────────────────────────────
const Color _paper = Colors.white;
const Color _ink = Color(0xFF0B0F14);
const Color _inkSoft = Color(0xFF4A5260);

// ─────────────────────────────────────────────────────────────────────────
// One sticker in the preview: a white card with the same design as the PDF.
//   stacked = true  (A4, almost square): QR on top, ITM code, item code.
//   stacked = false (thermal, wide):     QR on the left, three lines on the right.
// ─────────────────────────────────────────────────────────────────────────
class _LabelPreview extends StatelessWidget {
  const _LabelPreview({required this.item, required this.stacked});

  final LabelItem item;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceSm),
      clipBehavior: Clip.hardEdge, // a long code can never leave the card
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: AppTheme.borderRadiusSm,
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: stacked ? _stackedLayout() : _sideBySideLayout(),
    );
  }

  /// A4: QR on top (as big as the room allows), then two lines of text.
  Widget _stackedLayout() {
    return Column(
      children: [
        // Expanded + AspectRatio(1): the biggest square that fits above the text.
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: CustomPaint(painter: _QrPainter(item.qrText)),
            ),
          ),
        ),
        const SizedBox(height: AppTheme.spaceXs),
        Text(
          item.qrText, // "ITM-1201"
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        Text(
          item.code,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: _ink),
        ),
      ],
    );
  }

  /// Thermal: QR on the left, text on the right.
  Widget _sideBySideLayout() {
    return Row(
      children: [
        // AspectRatio(1) = a square as tall as the card allows.
        AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(painter: _QrPainter(item.qrText)),
        ),
        const SizedBox(width: AppTheme.spaceSm),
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
                  color: _ink,
                ),
              ),
              Text(
                item.code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: _ink),
              ),
              Text(
                item.lengthAndColor, // "6 m · MF"
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: _inkSoft),
              ),
            ],
          ),
        ),
      ],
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
    final ink = Paint()..color = _ink;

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
// One of the two size buttons (A4 / Thermal).
// Selected = light-green fill + green outline (the app-wide "selected" look).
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
    final TextTheme text = Theme.of(context).textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: AppTheme.borderRadiusMd,
      side: BorderSide(
        color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
        width: selected ? AppTheme.borderMedium : AppTheme.borderThin,
      ),
    );
    return Expanded(
      child: Material(
        color: selected ? AppTheme.secondaryContainer : AppTheme.surfaceColor,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: SizedBox(
            height: AppTheme.controlHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // The words stay dark; only the box shows what is selected.
                Text(title, style: text.labelLarge),
                Text(subtitle, style: text.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
