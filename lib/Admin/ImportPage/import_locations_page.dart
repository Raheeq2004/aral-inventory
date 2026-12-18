import 'package:aral_project/Admin/ImportPage/import_checker.dart'
    show ImportRowStatus;
import 'package:aral_project/Admin/ImportPage/import_file_saver.dart';
import 'package:aral_project/Admin/ImportPage/import_provider.dart'
    show ImportStep;
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/Admin/ImportPage/label_pdf_builder.dart';
import 'package:aral_project/Admin/ImportPage/labels_view.dart';
import 'package:aral_project/Admin/ImportPage/location_import_checker.dart';
import 'package:aral_project/Admin/ImportPage/locations_import_provider.dart';
import 'package:aral_project/Admin/providers/locations_repository.dart';
import 'package:aral_project/SharedComponents/offline_banner.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_badge.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// THE "SHELF LABELS" PAGE (the twin of ImportItemsPage). It is opened from
// the Import page, under "Reprint labels".
//
//   AppBar  "Shelf labels"  + online badge
//   ImportStepper           File · Check · Labels
//   the CURRENT screen      (chosen by provider.step)
//   the bottom bar          (its buttons depend on the step)
//
// The admin uploads the manager's Excel file (one sheet per warehouse), the
// page checks every row, saves the new shelves in the `locations` table and
// makes the QR stickers. Each QR holds the shelf code, e.g. "WH1-A1-01".
// ─────────────────────────────────────────────────────────────────────────
class ImportLocationsPage extends StatelessWidget {
  const ImportLocationsPage({super.key, this.reprintCodes});

  /// Set when the page is opened from "Reprint shelf labels": the shelves
  /// the admin picked. The page then shows only the labels screen.
  final List<String>? reprintCodes;

  @override
  Widget build(BuildContext context) {
    // The provider is created HERE, so it lives only while this page is open.
    return ChangeNotifierProvider(
      create: (ctx) {
        final provider = LocationsImportProvider(
          locationsRepo: ctx.read<LocationsRepository>(),
        );
        final codes = reprintCodes;
        if (codes != null) provider.showReprint(codes);
        return provider;
      },
      child: const _Scaffold(),
    );
  }
}

// Stateful only because it remembers one thing the provider does not:
// "the PDF is being created right now".
class _Scaffold extends StatefulWidget {
  const _Scaffold();

  @override
  State<_Scaffold> createState() => _ScaffoldState();
}

class _ScaffoldState extends State<_Scaffold> {
  bool _exporting = false;

  void _goBack() {
    final p = context.read<LocationsImportProvider>();
    // While saving or exporting we do not let the admin leave.
    if (p.busy || _exporting) return;
    // goBack() true  → the provider moved to the previous screen.
    // goBack() false → nothing to go back to inside the page: close it.
    if (!p.goBack()) Navigator.of(context).pop();
  }

  Future<void> _exportPdf(LocationsImportProvider p) async {
    setState(() => _exporting = true);
    try {
      // Built on another thread (Isolate) → the screen does not freeze.
      final bytes = await LabelPdfBuilder.build(
        p.labels,
        LabelFormat.a4,
        guides: p.cutGuides,
      );
      final name = 'ARAL_shelf_labels_${p.labelCount}.pdf';
      final path = await ImportFileSaver.save(
        fileName: name,
        bytes: bytes,
        mimeType: MimeType.pdf,
      );

      // After an `await` the screen may be gone: check before using context.
      if (!mounted) return;
      ImportFileSaver.notifySaved(context, name, path);
    } catch (e, st) {
      if (mounted) ImportFileSaver.notifyFailed(context, e, st);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<LocationsImportProvider>();

    // PopScope intercepts the phone's BACK button / swipe.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        appBar: AppBar(
          centerTitle: false,
          title: const Text('Shelf labels'),
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: (p.busy || _exporting) ? null : _goBack,
          ),
          actions: const [ConnectivityBadge(), SizedBox(width: 12)],
        ),
        body: Column(
          children: [
            // A reprint has only the labels screen: no steps to show.
            if (!p.isReprint) ImportStepper(current: p.step),
            Expanded(
              child: switch (p.step) {
                ImportStep.choose => const _ChooseView(),
                ImportStep.check => const _CheckView(),
                ImportStep.labels => const _LabelsView(),
              },
            ),
          ],
        ),
        // As the Scaffold's own bottom bar, pop-ups (snackbars) float ABOVE
        // it instead of covering the buttons.
        bottomNavigationBar: _bottomBar(p),
      ),
    );
  }

  // ───────────────────────── bottom bar ─────────────────────────

  Widget _bottomBar(LocationsImportProvider p) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      // SafeArea keeps the buttons above the phone's gesture bar.
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.spaceLg,
            AppTheme.spaceMd,
            AppTheme.spaceLg,
            AppTheme.spaceLg,
          ),
          // Redraw only the bar when the phone goes online / offline.
          child: ValueListenableBuilder<bool>(
            valueListenable: ConnectivityService.instance.isOnline,
            builder: (context, online, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _barChildren(p, online),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _barChildren(LocationsImportProvider p, bool online) {
    switch (p.step) {
      // ── step 1: choose the file ──
      case ImportStep.choose:
        final label = !p.hasFile
            ? 'Choose a file first'
            : !online
            ? 'Needs internet'
            : 'Check file';
        return [
          _PrimaryButton(
            label: label,
            loading: p.busy && p.hasFile,
            onPressed: (p.hasFile && online) ? p.checkFile : null,
          ),
        ];

      // ── step 2: the list of rows ──
      case ImportStep.check:
        // Came back from the labels: the shelves are already saved, so no
        // "Add" button here, only a way forward again.
        if (p.alreadyAdded) {
          return [
            const _Caption(
              text: 'These shelves are already added.',
              icon: Icons.check_circle_outline_rounded,
            ),
            _PrimaryButton(label: 'Next', onPressed: p.goToLabels),
          ];
        }
        final n = p.result?.newCount ?? 0;
        final existing = p.result?.existsRows.length ?? 0;
        if (n == 0) {
          if (existing > 0) {
            // Nothing new, but the shelves exist: labels can still be made.
            return [
              const _Caption(
                text: 'Nothing new to add. These shelves already exist.',
              ),
              _PrimaryButton(
                label: existing == 1
                    ? 'Make label for 1 shelf'
                    : 'Make labels for $existing shelves',
                icon: Icons.qr_code_2_rounded,
                onPressed: p.makeLabelsForFileShelves,
              ),
              const SizedBox(height: AppTheme.spaceSm),
              TextButton(
                onPressed: p.backToChoose,
                child: const Text('Choose another file'),
              ),
            ];
          }
          // Only errors: the only useful action is another file.
          return [
            const _Caption(text: 'Nothing new to add: every row has an error.'),
            _PrimaryButton(
              label: 'Choose another file',
              onPressed: p.backToChoose,
            ),
          ];
        }
        return [
          _Caption(
            text: 'Saved together: all $n or none.',
            icon: Icons.lock_outline,
          ),
          _PrimaryButton(
            label: !online
                ? 'Needs internet'
                : (n == 1
                      ? 'Add 1 shelf and make labels'
                      : 'Add $n shelves and make labels'),
            loading: p.busy,
            onPressed: online ? p.addShelves : null,
          ),
        ];

      // ── step 3: labels (the last step) ──
      case ImportStep.labels:
        return [
          _PrimaryButton(
            label: 'Export labels (PDF)',
            icon: Icons.print_outlined,
            loading: _exporting,
            onPressed: () => _exportPdf(p),
          ),
          const SizedBox(height: AppTheme.spaceSm),
          // The ONLY "Done": it closes the page.
          TextButton(
            onPressed: _exporting ? null : () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ];
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════
// SCREEN 1: choose the file
// ═════════════════════════════════════════════════════════════════════════
class _ChooseView extends StatelessWidget {
  const _ChooseView();

  Future<void> _pickFile(BuildContext context) async {
    // `read` (not `watch`): we only CALL a method here. Taken BEFORE `await`
    // because the screen could be gone when the picker comes back.
    final provider = context.read<LocationsImportProvider>();

    // Ask for ONE file, only .xlsx. Returns null when the admin cancels.
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (file == null) return;

    final bytes = await file.readAsBytes(); // the whole file in memory
    await provider.loadFile(file.name, bytes);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<LocationsImportProvider>();
    final TextTheme text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      children: [
        // Offline notice (the app's shared yellow banner).
        ValueListenableBuilder<bool>(
          valueListenable: ConnectivityService.instance.isOnline,
          builder: (context, online, _) {
            if (online) return const SizedBox.shrink(); // draws nothing
            return const OfflineBanner(
              message: 'Importing needs the internet, so connect first.',
            );
          },
        ),

        // A message from the provider (unreadable file, missing column...).
        if (p.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTheme.spaceMd),
            child: ImportBanner(text: p.error!),
          ),

        // Upload box (no file yet), a spinner while a big file is opened,
        // or the chosen file.
        if (p.hasFile)
          _FileCard(
            name: p.fileName ?? '',
            rows: p.fileRowCount,
            onRemove: p.removeFile,
          )
        else if (p.reading)
          const ImportCard(child: Center(child: CircularProgressIndicator()))
        else
          _UploadBox(onTap: () => _pickFile(context)),
        const SizedBox(height: AppTheme.spaceMd),

        // What the file must look like.
        ImportCard(
          child: Row(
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
                  'Columns: Warehouse, Rack, Shelf No. '
                  'Every sheet is read, so one sheet per warehouse is fine. '
                  'The code is built for you: WH1 + A1 + 01 = WH1-A1-01.',
                  style: text.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The big mint box: tap → file picker.
class _UploadBox extends StatelessWidget {
  const _UploadBox({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // A mint drop zone with a dashed border AND a real green button inside.
    // The whole box is tappable.
    return DashedBorderBox(
      color: AppTheme.accentColor,
      child: Material(
        color: AppTheme.secondaryContainer,
        borderRadius: AppTheme.borderRadiusMd,
        child: InkWell(
          borderRadius: AppTheme.borderRadiusMd,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppTheme.spaceXl,
              horizontal: AppTheme.spaceLg,
            ),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  const Icon(
                    Icons.table_chart_outlined,
                    size: AppTheme.badgeLg / 2,
                    color: AppTheme.primaryColor,
                  ),
                  const SizedBox(height: AppTheme.spaceMd),
                  Text('Excel file with shelves', style: text.titleMedium),
                  const SizedBox(height: AppTheme.spaceXs),
                  Text('.xlsx', style: text.bodyMedium),
                  const SizedBox(height: AppTheme.spaceLg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onTap,
                      icon: const Icon(
                        Icons.upload_file_rounded,
                        size: AppTheme.iconMd,
                      ),
                      label: const Text('Choose file'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The chosen file: name + how many rows it has + a remove button.
class _FileCard extends StatelessWidget {
  const _FileCard({
    required this.name,
    required this.rows,
    required this.onRemove,
  });

  final String name;
  final int rows;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return ImportCard(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      child: Row(
        children: [
          const Icon(
            Icons.table_chart_outlined,
            size: AppTheme.iconLg,
            color: AppTheme.primaryColor,
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis, // long names end with "..."
                  style: text.titleMedium,
                ),
                Text('$rows rows found', style: text.bodyMedium),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove file',
            onPressed: onRemove,
            icon: const Icon(
              Icons.close_rounded,
              color: AppTheme.textColorSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════
// SCREEN 2: check the rows
// ═════════════════════════════════════════════════════════════════════════
class _CheckView extends StatelessWidget {
  const _CheckView();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<LocationsImportProvider>();
    final result = p.result;
    if (result == null) return const SizedBox.shrink();

    final TextTheme text = Theme.of(context).textTheme;
    final issues = result.issueRows; // Exists + Error: the rows NOT added
    // "WH1 571 · WH2 360": how many NEW shelves each warehouse gets.
    final perWarehouse = [
      for (final e in result.newByWarehouse.entries) '${e.key} ${e.value}',
    ].join(' · ');

    // A CustomScrollView = a scrolling page made of "slivers". The summary
    // is ONE sliver; the problem rows are a LAZY list (only the rows on the
    // screen are built), so even 900 problem rows stay smooth.
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(AppTheme.spaceLg),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p.error != null) ...[
                  ImportBanner(text: p.error!),
                  const SizedBox(height: AppTheme.spaceMd),
                ],
                ImportCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${result.rows.length} shelves in the file',
                        style: text.titleMedium,
                      ),
                      const SizedBox(height: AppTheme.spaceSm),
                      _CountLine(
                        status: ImportRowStatus.newItem,
                        text: '${result.newCount} new',
                      ),
                      _CountLine(
                        status: ImportRowStatus.exists,
                        text: '${result.existsCount} already exist',
                      ),
                      _CountLine(
                        status: ImportRowStatus.error,
                        text: '${result.errorCount} with an error',
                      ),
                      if (perWarehouse.isNotEmpty) ...[
                        const SizedBox(height: AppTheme.spaceSm),
                        const Divider(height: 1),
                        const SizedBox(height: AppTheme.spaceSm),
                        Text(
                          'New: $perWarehouse',
                          style: text.bodyMedium?.copyWith(
                            color: AppTheme.textColorPrimary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppTheme.spaceLg),
                Text(
                  issues.isEmpty
                      ? 'Every row is new.'
                      : 'Rows that will not be added',
                  style: text.titleMedium,
                ),
                const SizedBox(height: AppTheme.spaceSm),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.spaceLg,
            0,
            AppTheme.spaceLg,
            AppTheme.spaceLg,
          ),
          sliver: SliverList.builder(
            itemCount: issues.length,
            itemBuilder: (context, i) => _RowTile(row: issues[i]),
          ),
        ),
      ],
    );
  }
}

/// "● 571 new": the status chip's icon + one number line of the summary.
class _CountLine extends StatelessWidget {
  const _CountLine({required this.status, required this.text});

  final ImportRowStatus status;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceXs),
      child: Row(
        children: [
          ImportStatusChip(status: status),
          const SizedBox(width: AppTheme.spaceMd),
          Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}

/// One problem row: code · "WH1 Locations · row 7" · message · outline chip.
class _RowTile extends StatelessWidget {
  const _RowTile({required this.row});

  final LocationRow row;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final isError = row.status == ImportRowStatus.error;

    // An error row can be half empty, so show what was read: "WH1 · A1 · —".
    final title = isError
        ? [
            row.warehouse,
            row.rack,
            row.shelf,
          ].map((v) => v.isEmpty ? '—' : v).join(' · ')
        : row.code;

    return Container(
      margin: const EdgeInsets.only(bottom: AppTheme.spaceSm),
      padding: const EdgeInsets.all(AppTheme.spaceMd),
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
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium,
                ),
                Text(
                  '${row.sheetName} · row ${row.rowNumber}',
                  style: text.bodyMedium,
                ),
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

// ═════════════════════════════════════════════════════════════════════════
// SCREEN 3: the labels
// ═════════════════════════════════════════════════════════════════════════
class _LabelsView extends StatelessWidget {
  const _LabelsView();

  /// How many stickers we draw as a preview.
  static const int _previewCount = 6;

  @override
  Widget build(BuildContext context) {
    // watch = rebuild when the cut-guides switch changes.
    final p = context.watch<LocationsImportProvider>();
    final TextTheme text = Theme.of(context).textTheme;

    final labels = p.labels;
    final shown = labels.take(_previewCount).toList();
    final count = p.labelCount;
    final sheets = p.sheetCount;
    final plural = count == 1 ? 'shelf' : 'shelves';
    final addedPlural = p.labelNewCount == 1 ? 'shelf' : 'shelves';

    // "571 shelves · WH1-A1-01 to WH2-D3-20"
    final range = labels.isEmpty
        ? ''
        : labels.length == 1
        ? labels.first.qrText
        : '${labels.first.qrText} to ${labels.last.qrText}';

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      children: [
        // Green note: the shelves are saved already.
        if (p.labelNewCount > 0) ...[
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
                    '${p.labelNewCount} $addedPlural added to the system',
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
        Text('$count $plural · $range', style: text.bodyMedium),
        const SizedBox(height: AppTheme.spaceLg),

        // ── preview grid: 2 columns, each cell has the sticker's real shape
        // (70 × 67.7 mm) and the same design as the PDF.
        GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: AppTheme.spaceSm,
          crossAxisSpacing: AppTheme.spaceSm,
          childAspectRatio: 70 / 67.7,
          shrinkWrap: true, // the grid is only as tall as its cells…
          physics:
              const NeverScrollableScrollPhysics(), // …the ListView scrolls
          children: [for (final label in shown) LabelPreview(item: label)],
        ),
        const SizedBox(height: AppTheme.spaceSm),
        Text(
          'Showing ${shown.length} of $count labels',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        const SizedBox(height: AppTheme.spaceLg),

        // ── print settings card
        ImportCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('A4 sheet · 70 × 67.7 mm', style: text.titleMedium),
              const SizedBox(height: AppTheme.spaceXs),
              Text(
                '$count labels on $sheets '
                '${sheets == 1 ? 'sheet' : 'sheets'} (12 per sheet)',
                style: text.bodyMedium?.copyWith(
                  color: AppTheme.textColorPrimary,
                ),
              ),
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
                        Text('Thin lines to cut along', style: text.bodySmall),
                      ],
                    ),
                  ),
                  Switch(
                    value: p.cutGuides,
                    onChanged: (_) => context
                        .read<LocationsImportProvider>()
                        .toggleCutGuides(),
                    activeTrackColor: AppTheme.primaryColor,
                  ),
                ],
              ),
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
// The main button of the bottom bar. It is the THEME's FilledButton (green,
// dark text), the same as every other page; this wrapper only adds
//   onPressed == null → greyed out by the theme (can't be used now)
//   loading == true   → shows a spinner and ignores taps
// ─────────────────────────────────────────────────────────────────────────
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppTheme.controlHeight,
      child: FilledButton(
        // While loading we give an EMPTY function instead of null: a null
        // would turn the button grey, but we want it to keep its colour and
        // show the spinner; the empty function simply ignores the tap.
        onPressed: loading ? () {} : onPressed,
        child: loading
            ? const SizedBox(
                width: AppTheme.iconMd,
                height: AppTheme.iconMd,
                child: CircularProgressIndicator(
                  strokeWidth: AppTheme.borderThick,
                  color: AppTheme.textColorPrimary,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: AppTheme.iconMd),
                    const SizedBox(width: AppTheme.spaceSm),
                  ],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                ],
              ),
      ),
    );
  }
}

/// The small grey line above a button ("Saved together: all 45 or none.").
class _Caption extends StatelessWidget {
  const _Caption({required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceSm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: AppTheme.iconSm,
              color: AppTheme.textColorSecondary,
            ),
            const SizedBox(width: AppTheme.spaceSm),
          ],
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}