import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 4d: screen 3 — "45 items added".
// The buttons (Make QR labels / Done) are in the page's bottom bar.
// ─────────────────────────────────────────────────────────────────────────
class ItemsAddedView extends StatelessWidget {
  const ItemsAddedView({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ImportProvider>();
    final saved = p.saved;
    final result = p.result;
    if (saved == null || result == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      children: [
        // The big confirmation.
        ImportCard(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 24),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppTheme.successContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 38,
                  color: AppTheme.onSuccessContainer,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '${saved.count} ${saved.count == 1 ? 'item' : 'items'} added',
                style: const TextStyle(
                  fontSize: 26,
                  height: 32 / 26,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textColorPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                saved.firstId == saved.lastId
                    ? 'ID ${saved.firstId}'
                    : 'IDs ${saved.firstId} to ${saved.lastId}',
                style: const TextStyle(
                  fontSize: 15,
                  height: 20 / 15,
                  color: AppTheme.textColorSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // What happened to every row of the file.
        ImportCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SummaryLine(
                icon: Icons.check_rounded,
                background: AppTheme.successContainer,
                color: AppTheme.onSuccessContainer,
                label: 'New items saved',
                value: result.newCount,
                showDivider: true,
              ),
              _SummaryLine(
                icon: Icons.drag_handle_rounded,
                background: AppTheme.warningContainer,
                color: AppTheme.warningColor,
                label: 'Skipped, already exist',
                value: result.existsCount,
                showDivider: true,
              ),
              _SummaryLine(
                icon: Icons.priority_high_rounded,
                background: AppTheme.errorContainer,
                color: AppTheme.errorColor,
                label: 'Rows with an error',
                value: result.errorCount,
                showDivider: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Why every item has its own QR.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.secondaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.qr_code_2_rounded,
                size: 20,
                color: AppTheme.onSecondaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Every item gets its own QR, from ${productLabel(saved.firstId)}'
                  '${saved.firstId == saved.lastId ? '' : ' to ${productLabel(saved.lastId)}'}. '
                  'It holds only the ID, so it never changes.',
                  style: const TextStyle(
                    fontSize: 14,
                    height: 20 / 14,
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
    required this.background,
    required this.color,
    required this.label,
    required this.value,
    required this.showDivider,
  });

  final IconData icon;
  final Color background;
  final Color color;
  final String label;
  final int value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: AppTheme.borderColor))
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: background, shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                color: AppTheme.textColorPrimary,
              ),
            ),
          ),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}