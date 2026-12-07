import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/Admin/ReportsPage/item_picker_page.dart';
import 'package:aral_project/SharedComponents/offline_banner.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// Screen 1 of the Import page: choose the Excel file (or reprint labels).
// (The button "Check file" is in the page's bottom bar.)
//
// No title and no grey sentence here on purpose: the app bar already says
// "Import items" and the box says "Choose Excel file", so the admin knows
// what to do without reading.
//
// This screen is a StatelessWidget now: it used to be stateful only to hold
// the two text fields for the ID range, and those are gone.
// ─────────────────────────────────────────────────────────────────────────
class ChooseFileView extends StatelessWidget {
  const ChooseFileView({super.key});

  Future<void> _pickFile(BuildContext context) async {
    // `read` (not `watch`): we only CALL a method here, we don't need to
    // redraw when the provider changes. Taken BEFORE `await` because the
    // screen could be gone when the picker comes back.
    final provider = context.read<ImportProvider>();

    // file_picker 13: ask for ONE file, only .xlsx. Returns null when the
    // admin cancels.
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (file == null) return;

    final bytes = await file.readAsBytes(); // the whole file in memory
    await provider.loadFile(file.name, bytes);
  }

  /// "Reprint labels": load the items, let the admin tick the ones he wants
  /// (the SAME picker as the Reports page), then show their labels.
  Future<void> _reprint(BuildContext context) async {
    final provider = context.read<ImportProvider>();
    // The Navigator is also taken before the first `await`, for the same
    // reason as the provider: `context` may be gone afterwards.
    final navigator = Navigator.of(context);

    // 1) all the items of the database (null = it failed; the provider put
    //    the reason in `error`, which the banner below shows).
    final rows = await provider.loadAllItems();
    if (rows == null) return;

    // 2) the picker. It returns an ItemPick, or null if the admin went back.
    final pick = await navigator.push<ItemPick>(
      MaterialPageRoute(
        builder: (_) => ItemPickerPage(
          catalog: ItemCatalog(rows),
          recent: const [],
          requireSelection: true, // nothing ticked = nothing to print
          confirmLabel: (n) =>
              n == 1 ? 'Make a label for 1 item' : 'Make labels for $n items',
        ),
      ),
    );
    if (pick == null) return;

    // 3) the provider turns the ticked items into labels and moves to the
    //    Labels screen.
    provider.previewReprintItems(pick.rows);
  }

  @override
  Widget build(BuildContext context) {
    // `watch` → this screen redraws whenever the provider calls
    // notifyListeners().
    final p = context.watch<ImportProvider>();

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      children: [
        // Offline notice (the app's shared yellow banner). The
        // ValueListenableBuilder redraws only this part when the phone goes
        // online/offline.
        ValueListenableBuilder<bool>(
          valueListenable: ConnectivityService.instance.isOnline,
          builder: (context, online, _) {
            if (online) return const SizedBox.shrink(); // draws nothing
            return const OfflineBanner(
              message: 'Importing needs the internet, so connect first.',
            );
          },
        ),

        // A message from the provider (unreadable file, missing column,
        // items that could not be loaded...).
        if (p.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTheme.spaceMd),
            child: ImportBanner(text: p.error!),
          ),

        // Upload box (no file yet), a spinner while a big file is opened,
        // or the chosen file.
        if (p.hasFile)
          _FileCard(provider: p)
        else if (p.reading)
          const _ReadingCard()
        else
          _UploadBox(onTap: () => _pickFile(context)),
        const SizedBox(height: AppTheme.spaceMd),

        _ReprintRow(busy: p.busy, onTap: () => _reprint(context)),
      ],
    );
  }
}

/// The light-green round/rounded icon holder used on this screen.
class _IconBubble extends StatelessWidget {
  const _IconBubble({
    required this.icon,
    required this.size,
    this.circle = false,
  });

  final IconData icon;
  final double size;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.secondaryContainer,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : AppTheme.borderRadiusMd,
      ),
      child: Icon(icon, size: AppTheme.iconLg, color: AppTheme.primaryColor),
    );
  }
}

/// The big dashed box: tap → file picker.
class _UploadBox extends StatelessWidget {
  const _UploadBox({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return DashedBorderBox(
      child: Material(
        // Material + InkWell = the tap ripple, clipped to the rounded corners.
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        child: InkWell(
          borderRadius: AppTheme.borderRadiusMd,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppTheme.space2xl,
              horizontal: AppTheme.spaceLg,
            ),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  const _IconBubble(
                    icon: Icons.table_chart_outlined,
                    size: AppTheme.badgeLg,
                    circle: true,
                  ),
                  const SizedBox(height: AppTheme.spaceMd),
                  Text('Choose Excel file', style: text.titleMedium),
                  const SizedBox(height: AppTheme.spaceXs),
                  Text('.xlsx', style: text.bodyMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The file that was chosen: name, rows found, and an ✕ to remove it.
class _FileCard extends StatelessWidget {
  const _FileCard({required this.provider});

  final ImportProvider provider;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return ImportCard(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      child: Row(
        children: [
          const _IconBubble(
            icon: Icons.table_chart_outlined,
            size: AppTheme.badgeMd,
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  provider.fileName ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis, // long names end with "..."
                  style: text.titleMedium,
                ),
                Text(
                  '${provider.fileRowCount} rows found',
                  style: text.bodyMedium,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove file',
            onPressed: provider.removeFile,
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

/// "Reprint labels": ONE tappable row. It opens the item picker, so the
/// admin never has to know (or type) an ID.
class _ReprintRow extends StatelessWidget {
  const _ReprintRow({required this.busy, required this.onTap});

  final bool busy; // true while the items are being loaded
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return ValueListenableBuilder<bool>(
      valueListenable: ConnectivityService.instance.isOnline,
      builder: (context, online, _) {
        // Loading the items needs the internet; the row is switched off
        // while offline or while something is already loading.
        final bool enabled = online && !busy;

        return Material(
          color: AppTheme.surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: AppTheme.borderRadiusMd,
            side: const BorderSide(
              color: AppTheme.borderColor,
              width: AppTheme.borderThin,
            ),
          ),
          child: InkWell(
            customBorder: RoundedRectangleBorder(
              borderRadius: AppTheme.borderRadiusMd,
            ),
            onTap: enabled ? onTap : null, // null = no tap, no ripple
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spaceMd),
              child: Row(
                children: [
                  const _IconBubble(
                    icon: Icons.qr_code_2_rounded,
                    size: AppTheme.badgeMd,
                  ),
                  const SizedBox(width: AppTheme.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Reprint labels', style: text.titleMedium),
                        Text(
                          online
                              ? 'Pick items already in the system'
                              : 'Needs internet',
                          style: text.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  // A spinner while loading, otherwise an arrow.
                  if (busy)
                    const SizedBox(
                      width: AppTheme.iconMd,
                      height: AppTheme.iconMd,
                      child: CircularProgressIndicator(
                        strokeWidth: AppTheme.borderThick,
                      ),
                    )
                  else
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.textColorSecondary,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shown for a moment while a big Excel file is being read.
class _ReadingCard extends StatelessWidget {
  const _ReadingCard();

  @override
  Widget build(BuildContext context) {
    return ImportCard(
      padding: const EdgeInsets.all(AppTheme.spaceXl),
      child: Row(
        children: [
          const SizedBox(
            width: AppTheme.iconLg,
            height: AppTheme.iconLg,
            child: CircularProgressIndicator(strokeWidth: AppTheme.borderThick),
          ),
          const SizedBox(width: AppTheme.spaceLg),
          Expanded(
            child: Text(
              'Reading the file…',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}
