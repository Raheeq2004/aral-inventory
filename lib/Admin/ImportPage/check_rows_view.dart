import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// Screen 2: the result of the check.
//   PINNED at the top: file summary + three tiles (New / Exist / Errors =
//   filters). They stay in view while the rows scroll underneath.
//   SCROLLING: the rule + "download skipped rows" link, then the rows.
//
// The rows use ListView.builder: it builds ONLY the rows that are on the
// screen. A sheet with 3,000 rows then stays smooth (a plain ListView would
// build all 3,000 at once).
//
// COLOUR RULE of this screen: the words and icons carry the meaning
// (New / Exists / Error); the numbers stay dark. Colour appears only on the
// chip's outline + icon, and on the outline of an error row.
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
          padding: const EdgeInsets.fromLTRB(
            AppTheme.spaceLg,
            AppTheme.spaceMd,
            AppTheme.spaceLg,
            AppTheme.spaceSm,
          ),
          child: _Header(provider: p, result: result),
        ),
        // Expanded = "the list takes ALL the room that is left".
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.spaceLg,
              0,
              AppTheme.spaceLg,
              AppTheme.spaceXl,
            ),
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
    final TextTheme text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // An error from "Add items" (saving failed...) shows right here.
        if (provider.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTheme.spaceMd),
            child: ImportBanner(text: provider.error!),
          ),

        Row(
          children: [
            Container(
              width: AppTheme.badgeMd,
              height: AppTheme.badgeMd,
              decoration: const BoxDecoration(
                color: AppTheme.secondaryContainer,
                borderRadius: AppTheme.borderRadiusMd,
              ),
              child: const Icon(
                Icons.table_chart_outlined,
                size: AppTheme.iconMd,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(width: AppTheme.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    provider.fileName ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium,
                  ),
                  Text(
                    '${result.rows.length} rows checked',
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: provider.backToChoose,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
              ),
              child: const Text('Change file'),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceMd),

        // Three tiles; tapping one filters the list below.
        Row(
          children: [
            Expanded(
              child: _ResultTile(
                count: result.newCount,
                label: 'New',
                active: _isOn(ImportFilter.newItems),
                onTap: () => provider.toggleFilter(ImportFilter.newItems),
              ),
            ),
            const SizedBox(width: AppTheme.spaceSm),
            Expanded(
              child: _ResultTile(
                count: result.existsCount,
                label: 'Exist',
                active: _isOn(ImportFilter.exists),
                onTap: () => provider.toggleFilter(ImportFilter.exists),
              ),
            ),
            const SizedBox(width: AppTheme.spaceSm),
            Expanded(
              child: _ResultTile(
                count: result.errorCount,
                label: 'Errors',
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
      padding: const EdgeInsets.only(bottom: AppTheme.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Same code and length = already exists. '
            'Same code, new length = new item.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (skipped > 0)
            TextButton.icon(
              onPressed: onDownload, // null → greyed out
              icon: const Icon(Icons.download_rounded, size: AppTheme.iconMd),
              label: Text(
                skipped == 1
                    ? 'Download the skipped row'
                    : 'Download the $skipped skipped rows',
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
                padding: EdgeInsets.zero, // lines up with the text above
                minimumSize: const Size(0, AppTheme.controlHeight - 8),
              ),
            ),
        ],
      ),
    );
  }
}

/// One filter tile: a dark number and a grey word. The chosen tile gets a
/// green outline (the same "selected = green" rule as the chips elsewhere).
class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.count,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final int count;
  final String label;
  final bool active; // this filter is chosen
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: AppTheme.borderRadiusMd,
      side: BorderSide(
        color: active ? AppTheme.primaryColor : AppTheme.borderColor,
        width: active ? AppTheme.borderMedium : AppTheme.borderThin,
      ),
    );

    return Material(
      // AURORA: the chosen tile also gets the pale mint fill.
      color: active ? AppTheme.secondaryContainer : AppTheme.surfaceColor,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceMd,
            vertical: AppTheme.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$count',
                style: text.headlineMedium?.copyWith(
                  color: AppTheme.textColorPrimary,
                ),
              ),
              Text(label, style: text.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}

/// One checked row: code · "Row 7 · 4.5 m · SL" · message · outline chip.
class _RowTile extends StatelessWidget {
  const _RowTile({required this.row});

  final ImportRow row;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // "Row 7 · 4.5 m · SL"  (a part is added only when it has a value)
    final meta = [
      'Row ${row.rowNumber}',
      if (row.length > 0) lengthText(row.length),
      if (row.color.isNotEmpty) row.color,
    ].join(' · ');

    final isError = row.status == ImportRowStatus.error;

    return Container(
      margin: const EdgeInsets.only(bottom: AppTheme.spaceSm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMd,
        vertical: AppTheme.spaceMd,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        // An error row gets a red outline so it stands out in the list
        // (the same rule as the error banner: outline, never a red fill).
        border: Border.all(
          color: isError ? AppTheme.errorColor : AppTheme.borderColor,
          width: isError ? AppTheme.borderMedium : AppTheme.borderThin,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.code.isEmpty ? '(no code)' : row.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium,
                ),
                Text(meta, style: text.bodyMedium),
                if (row.message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppTheme.spaceXs),
                    // dark text: only the chip and the outline are coloured
                    child: Text(
                      row.message,
                      style: text.bodyMedium?.copyWith(
                        color: AppTheme.textColorPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppTheme.spaceSm),
          ImportStatusChip(status: row.status),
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
    return ImportCard(
      child: Center(
        child: Text(
          'No rows here.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}