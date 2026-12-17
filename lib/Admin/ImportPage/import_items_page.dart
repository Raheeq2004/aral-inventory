import 'package:aral_project/Admin/ImportPage/check_rows_view.dart';
import 'package:aral_project/Admin/ImportPage/choose_file_view.dart';
import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/ImportPage/import_file_saver.dart';
import 'package:aral_project/Admin/ImportPage/import_files.dart';
import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:aral_project/Admin/ImportPage/label_pdf_builder.dart';
import 'package:aral_project/Admin/ImportPage/labels_view.dart';
import 'package:aral_project/Admin/providers/items_repository.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_badge.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// THE PAGE. It glues everything together:
//
//   AppBar  "Import items"  + online badge
//   ImportStepper           File · Check · Labels
//   the CURRENT screen      (chosen by provider.step)
//   the bottom bar          (its buttons depend on the step)
//
// Open it with:
//   Navigator.of(context).push(
//     MaterialPageRoute(builder: (_) => const ImportItemsPage()),
//   );
// ─────────────────────────────────────────────────────────────────────────
class ImportItemsPage extends StatelessWidget {
  const ImportItemsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // The provider is created HERE, so it lives only while this page is open:
    // close the page → the memory (file, rows, labels) is thrown away.
    // `ctx.read<ItemsRepository>()` takes the repository that main.dart
    // already provides to the whole app.
    return ChangeNotifierProvider(
      create: (ctx) => ImportProvider(itemsRepo: ctx.read<ItemsRepository>()),
      child: const _ImportScaffold(),
    );
  }
}

// Stateful only because it remembers one thing the provider does not:
// "a file is being exported right now" (PDF / Excel creation).
class _ImportScaffold extends StatefulWidget {
  const _ImportScaffold();

  @override
  State<_ImportScaffold> createState() => _ImportScaffoldState();
}

class _ImportScaffoldState extends State<_ImportScaffold> {
  bool _exporting = false;

  // ───────────────────────── going back ─────────────────────────

  void _goBack() {
    final p = context.read<ImportProvider>();
    // While saving or exporting we do not let the admin leave.
    if (p.busy || _exporting) return;
    // goBack() true  → the provider moved to the previous screen.
    // goBack() false → nothing to go back to inside the page: close it.
    if (!p.goBack()) Navigator.of(context).pop();
  }

  // ───────────────────────── exports ─────────────────────────

  /// "ARAL_item_codes_1201-1245.xlsx"
  String _excelName(List<LabelItem> items) {
    if (items.isEmpty) return 'ARAL_item_codes.xlsx';
    final first = items.first.id;
    final last = items.last.id;
    return 'ARAL_item_codes_${first == last ? '$first' : '$first-$last'}.xlsx';
  }

  Future<void> _exportPdf(ImportProvider p) async {
    setState(() => _exporting = true);
    try {
      final isA4 = p.labelSize == LabelSize.a4;
      final format = isA4 ? LabelFormat.a4 : LabelFormat.thermal;

      // Built on another thread (Isolate) → the screen does not freeze.
      final bytes = await LabelPdfBuilder.build(
        p.labelItems,
        format,
        guides: isA4 && p.cutGuides, // guides exist only on A4 sheets
      );
      final name = LabelPdfBuilder.fileName(p.labelItems, format);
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

  Future<void> _exportExcel(ImportProvider p) async {
    setState(() => _exporting = true);
    try {
      // Built on another thread (see ImportFiles.codesSheetOffThread: it is
      // a static method on purpose, so nothing from this page is copied).
      final items = p.labelItems;
      final bytes = await ImportFiles.codesSheetOffThread(items);
      final name = _excelName(items);
      final path = await ImportFileSaver.save(
        fileName: name,
        bytes: bytes,
        mimeType: MimeType.microsoftExcel,
      );
      if (!mounted) return;
      ImportFileSaver.notifySaved(context, name, path);
    } catch (e, st) {
      if (mounted) ImportFileSaver.notifyFailed(context, e, st);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// The rows that will NOT be added (Exists + Error), as an Excel file.
  Future<void> _downloadSkipped(ImportProvider p) async {
    setState(() => _exporting = true);
    try {
      final skipped = (p.result?.rows ?? const <ImportRow>[])
          .where((r) => r.status != ImportRowStatus.newItem)
          .toList();
      const name = 'ARAL_skipped_rows.xlsx';
      final path = await ImportFileSaver.save(
        fileName: name,
        bytes: ImportFiles.skippedRows(skipped),
        mimeType: MimeType.microsoftExcel,
      );
      if (!mounted) return;
      ImportFileSaver.notifySaved(context, name, path);
    } catch (e, st) {
      if (mounted) ImportFileSaver.notifyFailed(context, e, st);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  // ───────────────────────── the page ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ImportProvider>();

    // Reprinting only needs the labels screen, so the 4-step bar is hidden.
    final showStepper =
        !(p.step == ImportStep.labels && p.labelSource == LabelSource.reprint);

    // PopScope intercepts the phone's BACK button / swipe. canPop: false =
    // "don't close the page by yourself, ask me" → we call _goBack().
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        appBar: AppBar(
          centerTitle: false,
          title: const Text('Import items'),
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: (p.busy || _exporting) ? null : _goBack,
          ),
          actions: const [ConnectivityBadge(), SizedBox(width: 12)],
        ),
        body: Column(
          children: [
            if (showStepper) ImportStepper(current: p.step),
            Expanded(
              // The screen that matches the current step.
              child: switch (p.step) {
                ImportStep.choose => const ChooseFileView(),
                ImportStep.check => CheckRowsView(
                  onDownloadSkipped: _exporting
                      ? null
                      : () => _downloadSkipped(p),
                ),
                ImportStep.labels => const LabelsView(),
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

  Widget _bottomBar(ImportProvider p) {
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
              mainAxisSize:
                  MainAxisSize.min, // the bar is only as tall as needed
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _barChildren(p, online),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _barChildren(ImportProvider p, bool online) {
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
      // One button does both jobs: it SAVES the new items and then goes
      // straight to the labels. (The "download skipped rows" link lives on
      // the screen itself, so this bar stays small.)
      case ImportStep.check:
        // Came back from the labels: the items are already saved, so no
        // "Add" button here, only a way forward again.
        if (p.alreadyAdded) {
          return [
            const _Caption(
              text: 'These items are already added.',
              icon: Icons.check_circle_outline_rounded,
            ),
            _PrimaryButton(label: 'Next', onPressed: p.goToLabels),
          ];
        }
        final n = p.result?.newCount ?? 0;
        final existing = p.existingLabelCount;
        if (n == 0) {
          // Nothing new. If some rows are items that already exist, the
          // admin can still make their labels (nothing is saved).
          if (existing > 0) {
            return [
              const _Caption(
                text: 'Nothing new to add. These items already exist.',
              ),
              _PrimaryButton(
                label: existing == 1
                    ? 'Make label for 1 item'
                    : 'Make labels for $existing items',
                icon: Icons.qr_code_2_rounded,
                onPressed: p.makeLabelsForExisting,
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
            const _Caption(
              text: 'Nothing new to add: every row has an error.',
            ),
            _PrimaryButton(
              label: 'Choose another file',
              onPressed: p.backToChoose,
            ),
          ];
        }
        return [
          // Some rows already exist: let the admin print their labels too.
          if (existing > 0)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: p.includeExisting,
              onChanged: p.busy ? null : (_) => p.toggleIncludeExisting(),
              title: Text(
                existing == 1
                    ? 'Also make a label for the 1 existing item'
                    : 'Also make labels for the $existing existing items',
              ),
            ),
          _Caption(
            text: 'Saved together: all $n or none.',
            icon: Icons.lock_outline,
          ),
          _PrimaryButton(
            label: !online
                ? 'Needs internet'
                : (n == 1
                      ? 'Add 1 item and make labels'
                      : 'Add $n items and make labels'),
            loading: p.busy,
            onPressed: online ? p.addItems : null,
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
          // The theme's outlined button: no manual colours or radius.
          SizedBox(
            height: AppTheme.controlHeight,
            child: OutlinedButton.icon(
              onPressed: _exporting ? null : () => _exportExcel(p),
              icon: const Icon(
                Icons.table_chart_outlined,
                size: AppTheme.iconMd,
              ),
              label: const Text('Excel sheet with ITM codes'),
            ),
          ),
          const SizedBox(height: AppTheme.spaceSm),
          // The ONLY "Done": it closes the Import page.
          TextButton(
            onPressed: _exporting ? null : () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ];
    }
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
                // dark spinner: it sits on the green button, like its text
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