import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// Screen 3: "45 items added".
// The buttons (Make QR labels / Done) are in the page's bottom bar.
//
// The admin never sees the database ID numbers, but he DOES see the codes
// printed on the stickers ("ITM-1201"), so this screen speaks in those
// codes, not in "IDs".
// ─────────────────────────────────────────────────────────────────────────
class ItemsAddedView extends StatelessWidget {
  const ItemsAddedView({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ImportProvider>();
    final saved = p.saved;
    final result = p.result;
    if (saved == null || result == null) return const SizedBox.shrink();

    final TextTheme text = Theme.of(context).textTheme;

    // "ITM-1201" or "ITM-1201 to ITM-1245": the codes on the new stickers.
    final String codes = saved.firstId == saved.lastId
        ? productLabel(saved.firstId)
        : '${productLabel(saved.firstId)} to ${productLabel(saved.lastId)}';

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      children: [
        // The big confirmation: a SOLID brand-green circle with a white check.
        ImportCard(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.spaceLg,
            AppTheme.space2xl,
            AppTheme.spaceLg,
            AppTheme.spaceXl,
          ),
          child: Column(
            children: [
              Container(
                width: AppTheme.badgeLg,
                height: AppTheme.badgeLg,
                decoration: const BoxDecoration(
                  color: AppTheme.primaryColor,
                  borderRadius: AppTheme.borderRadiusMd, // use borderRadiusSm for the small 24-px ones
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: AppTheme.iconLg + AppTheme.spaceSm, // 32
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: AppTheme.spaceLg),
              Text(
                '${saved.count} ${saved.count == 1 ? 'item' : 'items'} added',
                style: text.headlineMedium?.copyWith(
                  color: AppTheme.textColorPrimary,
                ),
              ),
              const SizedBox(height: AppTheme.spaceXs),
              Text(codes, style: text.bodyMedium),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.spaceMd),

        // What happened to every row of the file. Icons are plain grey and
        // the numbers are dark: the words say what each line means.
        ImportCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SummaryLine(
                icon: Icons.check_rounded,
                label: 'New items saved',
                value: result.newCount,
                showDivider: true,
              ),
              _SummaryLine(
                icon: Icons.drag_handle_rounded,
                label: 'Skipped, already exist',
                value: result.existsCount,
                showDivider: true,
              ),
              _SummaryLine(
                icon: Icons.error_outline_rounded,
                label: 'Rows with an error',
                value: result.errorCount,
                showDivider: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.spaceMd),

        // One short line about the QR labels (the long explanation is gone).
        Container(
          padding: const EdgeInsets.all(AppTheme.spaceMd),
          decoration: const BoxDecoration(
            color: AppTheme.secondaryContainer,
            borderRadius: AppTheme.borderRadiusMd,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.qr_code_2_rounded,
                size: AppTheme.iconMd,
                color: AppTheme.onSecondaryContainer,
              ),
              const SizedBox(width: AppTheme.spaceMd),
              Expanded(
                child: Text(
                  'Each item gets its own QR label.',
                  style: text.bodyMedium?.copyWith(
                    color: AppTheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.showDivider,
  });

  final IconData icon;
  final String label;
  final int value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: AppTheme.borderColor))
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: AppTheme.badgeSm,
            height: AppTheme.badgeSm,
            decoration: const BoxDecoration(
              color: AppTheme.borderColor, // light grey circle
              borderRadius: AppTheme.borderRadiusMd, // use borderRadiusSm for the small 24-px ones
            ),
            child: Icon(
              icon,
              size: AppTheme.iconSm,
              color: AppTheme.textColorSecondary,
            ),
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(child: Text(label, style: text.bodyLarge)),
          Text(
            '$value',
            style: text.titleMedium?.copyWith(color: AppTheme.textColorPrimary),
          ),
        ],
      ),
    );
  }
}
