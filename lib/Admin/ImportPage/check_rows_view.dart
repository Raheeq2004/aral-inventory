import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 4c: screen 2 — the result of the check.
//   PINNED at the top: file summary + three tiles (New / Exist / Errors =
//   filters). They stay in view while the rows scroll underneath.
//   SCROLLING: the rule + "download skipped rows" link, then the rows.
//
// The rows use ListView.builder: it builds ONLY the rows that are on the
// screen. A sheet with 3,000 rows then stays smooth (a plain ListView would
// build all 3,000 at once).
// ─────────────────────────────────────────────────────────────────────────
class CheckRowsView extends StatelessWidget {
  const CheckRowsView({super.key, this.onDownloadSkipped});

  /// Saves the skipped rows as an Excel file. Given by the page (it owns the
  /// "busy exporting" state); null → the link is greyed out.
  final VoidCallback? onDownloadSkipped;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ImportProvider>();
    final result = p.result;
    if (result == null) return const SizedBox.shrink(); // safety only

    final rows = p.visibleRows;

    // Column = the header on top (it never scrolls) and the list under it.
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: _Header(provider: p, result: result),
        ),
        // Expanded = "the list takes ALL the room that is left".
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            // item 0 = the intro (rule + download link), then one item per
            // row. When the filter shows nothing we add ONE item for the
            // empty message.
            itemCount: rows.isEmpty ? 2 : rows.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return _ListIntro(
                  skipped: result.existsCount + result.errorCount,
                  onDownload: onDownloadSkipped,
                );
              }
              if (rows.isEmpty) return const _EmptyFilter();
              return _RowTile(row: rows[i - 1]);
            },
          ),
        ),
      ],
    );
  }
}

/// File summary + the three result tiles (pinned at the top).
class _Header extends StatelessWidget {
  const _Header({required this.provider, required this.result});

  final ImportProvider provider;
  final ImportCheckResult result;

  // A filter tile is "on" when its filter is chosen. The combined filter
  // `issues` (used by the design) lights up Exist + Errors.
  bool _isOn(ImportFilter f) =>
      provider.filter == f ||
      (provider.filter == ImportFilter.issues && f != ImportFilter.newItems);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // An error from "Add items" (saving failed...) shows right here.
        if (provider.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ImportBanner(
              kind: ImportBannerKind.error,
              text: provider.error!,
            ),
          ),

        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppTheme.successContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.table_chart_outlined,
                size: 20,
                color: AppTheme.onSuccessContainer,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    provider.fileName ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 20 / 15,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textColorPrimary,
                    ),
                  ),
                  Text(
                    '${result.rows.length} rows checked',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 18 / 13,
                      color: AppTheme.textColorSecondary,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: provider.backToChoose,
              child: const Text('Change file'),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Three tiles; tapping one filters the list below.
        Row(
          children: [
            Expanded(
              child: _ResultTile(
                count: result.newCount,
                label: 'New',
                color: AppTheme.onSuccessContainer,
                active: _isOn(ImportFilter.newItems),
                onTap: () => provider.toggleFilter(ImportFilter.newItems),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ResultTile(
                count: result.existsCount,
                label: 'Exist',
                color: AppTheme.warningColor,
                active: _isOn(ImportFilter.exists),
                onTap: () => provider.toggleFilter(ImportFilter.exists),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ResultTile(
                count: result.errorCount,
                label: 'Errors',
                color: AppTheme.errorColor,
                active: _isOn(ImportFilter.errors),
                onTap: () => provider.toggleFilter(ImportFilter.errors),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// First item of the list: the rule in one line + the download link.
/// It scrolls away with the rows, so the pinned header stays small.
class _ListIntro extends StatelessWidget {
  const _ListIntro({required this.skipped, required this.onDownload});

  final int skipped; // rows that will NOT be added (Exist + Errors)
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Same code and same length = already exists. '
            'Same code with a new length = new item.',
            style: TextStyle(
              fontSize: 12,
              height: 16 / 12,
              color: AppTheme.textColorSecondary,
            ),
          ),
          if (skipped > 0)
            TextButton.icon(
              onPressed: onDownload, // null → greyed out
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(
                skipped == 1
                    ? 'Download the skipped row'
                    : 'Download the $skipped skipped rows',
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
                padding: EdgeInsets.zero, // lines up with the text above
                minimumSize: const Size(0, 40),
              ),
            ),
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.count,
    required this.label,
    required this.color,
    required this.active,
    required this.onTap,
  });

  final int count;
  final String label;
  final Color color;
  final bool active; // this filter is chosen
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceColor,
      // The border gets thicker + orange when the tile is chosen.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: active ? AppTheme.secondaryColor : AppTheme.borderColor,
          width: active ? 2 : 1,
        ),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 24,
                  height: 28 / 24,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  height: 16 / 13,
                  color: AppTheme.textColorSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One checked row: icon · code · "Row 7 · 4.5 m · SL" · message · chip.
class _RowTile extends StatelessWidget {
  const _RowTile({required this.row});

  final ImportRow row;

  @override
  Widget build(BuildContext context) {
    // A `switch` EXPRESSION picks the colours + text for the row's status.
    final (Color bg, Color fg, String chip, IconData icon) = switch (row.status) {
      ImportRowStatus.newItem => (
        AppTheme.successContainer,
        AppTheme.onSuccessContainer,
        'New',
        Icons.add_rounded,
      ),
      ImportRowStatus.exists => (
        AppTheme.warningContainer,
        AppTheme.warningColor,
        'Exists',
        Icons.drag_handle_rounded, // two lines = "equals"
      ),
      ImportRowStatus.error => (
        AppTheme.errorContainer,
        AppTheme.errorColor,
        'Error',
        Icons.priority_high_rounded,
      ),
    };

    // "Row 7 · 4.5 m · SL"  (a part is added only when it has a value)
    final meta = [
      'Row ${row.rowNumber}',
      if (row.length > 0) lengthText(row.length),
      if (row.color.isNotEmpty) row.color,
    ].join(' · ');

    final isError = row.status == ImportRowStatus.error;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          // error rows get a soft red outline so they stand out in the list
          color: isError
              ? AppTheme.errorColor.withValues(alpha: 0.35)
              : AppTheme.borderColor,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.code.isEmpty ? '(no code)' : row.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 20 / 15,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textColorPrimary,
                  ),
                ),
                Text(
                  meta,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 18 / 13,
                    color: AppTheme.textColorSecondary,
                  ),
                ),
                if (row.message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      row.message,
                      style: TextStyle(fontSize: 13, height: 18 / 13, color: fg),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ImportChip(text: chip, background: bg, foreground: fg, bold: true),
        ],
      ),
    );
  }
}

/// Shown when the chosen filter has no rows.
class _EmptyFilter extends StatelessWidget {
  const _EmptyFilter();

  @override
  Widget build(BuildContext context) {
    return const ImportCard(
      child: Center(
        child: Text(
          'No rows here.',
          style: TextStyle(fontSize: 14, color: AppTheme.textColorSecondary),
        ),
      ),
    );
  }
}