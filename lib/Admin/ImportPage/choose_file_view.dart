import 'package:aral_project/Admin/ImportPage/import_locations_page.dart';
import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/Admin/ImportPage/reprint_by_code_page.dart';
import 'package:aral_project/Admin/ImportPage/reprint_shelves_page.dart';
import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/providers/locations_repository.dart';
import 'package:aral_project/SharedComponents/offline_banner.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// Screen 1 of the Import page. Two sections, so it is clear what each button
// is for:
//
//   Items    Import items (Excel)  ·  Reprint item labels
//   Shelves  Import shelves (Excel) ·  Reprint shelf labels
//
// "Import items" picks the file HERE (the bottom bar then says "Check file").
// The three other rows open their own page.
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

  /// "Import shelves": its own page (Excel of the shelves → check → labels).
  void _importShelves(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ImportLocationsPage()),
    );
  }

  /// "Reprint shelf labels": the picker page returns the codes of the shelves
  /// the admin picked; the labels page then shows their stickers.
  Future<void> _reprintShelves(BuildContext context) async {
    // Taken BEFORE the `await`: `context` may be gone afterwards.
    final navigator = Navigator.of(context);
    final locations = context.read<LocationsRepository>();

    final codes = await navigator.push<List<String>>(
      MaterialPageRoute(
        builder: (_) => ReprintShelvesPage(
          // `refresh: true` = download the shelves again, not the old copy.
          loadCodes: () => locations.loadCodes(refresh: true),
        ),
      ),
    );
    if (codes == null || codes.isEmpty) return;

    await navigator.push<void>(
      MaterialPageRoute(builder: (_) => ImportLocationsPage(reprintCodes: codes)),
    );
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

        // ───────── Items ─────────
        const _SectionTitle('Items'),
        // No file yet → the "Import items" row; a spinner while a big file is
        // opened; then the chosen file (the bottom bar says "Check file").
        if (p.hasFile)
          _FileCard(provider: p)
        else if (p.reading)
          const _ReadingCard()
        else
          _ActionRow(
            icon: Icons.upload_file_rounded,
            title: 'Import items',
            subtitle: 'From an Excel file',
            highlighted: true,
            onTap: () => _pickFile(context),
          ),
        const SizedBox(height: AppTheme.spaceSm),
        _ActionRow(
          icon: Icons.qr_code_2_rounded,
          title: 'Reprint item labels',
          subtitle: 'By item code',
          needsInternet: true,
          busy: p.busy,
          onTap: () => _reprint(context),
        ),
        const SizedBox(height: AppTheme.spaceLg),

        // ───────── Shelves ─────────
        const _SectionTitle('Shelves'),
        _ActionRow(
          icon: Icons.upload_file_rounded,
          title: 'Import shelves',
          subtitle: 'From an Excel file',
          highlighted: true,
          onTap: () => _importShelves(context),
        ),
        const SizedBox(height: AppTheme.spaceSm),
        _ActionRow(
          icon: Icons.place_outlined,
          title: 'Reprint shelf labels',
          subtitle: 'Pick warehouse and rack',
          needsInternet: true,
          onTap: () => _reprintShelves(context),
        ),
      ],
    );
  }
}

/// The light-green round/rounded icon holder used on this screen.
class _IconBubble extends StatelessWidget {
  const _IconBubble({
    required this.icon,
    required this.size,
    this.color = AppTheme.secondaryContainer,
  }) : circle = false;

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

/// A small grey title above a group of rows: "Items" / "Shelves".
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceSm),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: AppTheme.textColorSecondary,
        ),
      ),
    );
  }
}

/// ONE tappable row: icon · title · a short line · arrow.
///   highlighted    → mint fill + green outline: the "bring a file" actions
///   needsInternet  → switched off (and says so) while the phone is offline
///   busy           → a spinner instead of the arrow, and no taps
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
    this.needsInternet = false,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;
  final bool needsInternet;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // Redraw only this row when the phone goes online / offline.
    return ValueListenableBuilder<bool>(
      valueListenable: ConnectivityService.instance.isOnline,
      builder: (context, online, _) {
        final bool blocked = needsInternet && !online;
        final bool enabled = !blocked && !busy;

        final shape = RoundedRectangleBorder(
          borderRadius: AppTheme.borderRadiusMd,
          side: BorderSide(
            color: highlighted ? AppTheme.primaryColor : AppTheme.borderColor,
            width: highlighted ? AppTheme.borderMedium : AppTheme.borderThin,
          ),
        );

        return Material(
          color: highlighted
              ? AppTheme.secondaryContainer
              : AppTheme.surfaceColor,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: enabled ? onTap : null, // null = no tap, no ripple
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spaceMd),
              child: Row(
                children: [
                  _IconBubble(
                    icon: icon,
                    size: AppTheme.badgeMd,
                    // white on the mint row, mint on the white rows
                    color: highlighted
                        ? AppTheme.surfaceColor
                        : AppTheme.secondaryContainer,
                  ),
                  const SizedBox(width: AppTheme.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.titleMedium),
                        Text(
                          blocked ? 'Needs internet' : subtitle,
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