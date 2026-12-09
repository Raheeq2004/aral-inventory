import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/Admin/ImportPage/reprint_by_code_page.dart';
import 'package:aral_project/Admin/Models/item_row.dart';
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

  /// "Reprint labels": open the page where the admin TYPES the item code
  /// and the length of each item he wants, then show their labels.
  Future<void> _reprint(BuildContext context) async {
    final provider = context.read<ImportProvider>();
    // The Navigator is also taken before the `await`, for the same reason as
    // the provider: `context` may be gone afterwards.
    final navigator = Navigator.of(context);

    // The new page gets the provider's lookup as a plain function. A page
    // opened with `push` sits OUTSIDE this page's provider, so it could not
    // read the provider itself.
    // It returns the items that were found, or null if the admin went back.
    final rows = await navigator.push<List<ItemRow>>(
      MaterialPageRoute(
        builder: (_) => ReprintByCodePage(lookup: provider.findItemsByCode),
      ),
    );
    if (rows == null || rows.isEmpty) return;

    // The provider turns the items into labels and moves to the Labels step.
    provider.previewReprintItems(rows);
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
    this.color = AppTheme.secondaryContainer,
  });

  final IconData icon;
  final double size;
  final bool circle;

  /// The bubble's fill. White is used on the mint upload box, where a mint
  /// bubble would disappear.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: AppTheme
            .borderRadiusMd, // use borderRadiusSm for the small 24-px ones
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

    // AURORA: the old box was white on a white page, with only a thin
    // dashed line, so it did not look like something you can press.
    // Now it is a MINT drop zone with a bright dashed border AND a real
    // green "Choose file" button inside it. The whole box is still tappable.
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
                  const _IconBubble(
                    icon: Icons.table_chart_outlined,
                    size: AppTheme.badgeLg,
                    circle: false,
                    color: AppTheme.surfaceColor,
                  ),
                  const SizedBox(height: AppTheme.spaceMd),
                  Text('Excel file', style: text.titleMedium),
                  const SizedBox(height: AppTheme.spaceXs),
                  Text('.xlsx', style: text.bodyMedium),
                  const SizedBox(height: AppTheme.spaceLg),
                  // The button. SizedBox(width: infinity) = full width.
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

/// "Reprint labels": ONE tappable row. It opens the page where the admin
/// types an item code and a length (no IDs, no downloading every item).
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
                              ? 'Type item code and length'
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
