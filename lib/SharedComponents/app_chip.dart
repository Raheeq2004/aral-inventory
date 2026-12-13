import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The app's small status pill: an ICON + a WORD + a coloured OUTLINE.
///
/// Fix 3.10: StatusChip (Staff, Transactions) and ImportStatusChip (Import)
/// were two copies of this same pill. Now both just choose the colours,
/// icon and word, and this widget draws it, so every chip in the app has
/// the same shape, border and text style.
///
/// Rule of the app: colour lives on the border and the icon only; the
/// text is always dark, and the word + icon mean it works without colour.
///
///   AppChip(label: 'Active', icon: Icons.check_rounded,
///           outline: AppTheme.successColor)
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.icon,
    required this.outline,
    Color? iconColor,
    this.fill = AppTheme.surfaceColor,
    this.compact = false,
  }) : iconColor = iconColor ?? outline; // no icon colour given = outline's

  final String label;
  final IconData icon;

  /// Border colour.
  final Color outline;

  /// Icon colour (defaults to the outline colour).
  final Color iconColor;

  /// Background (white unless a chip needs a soft fill, like Pending).
  final Color fill;

  /// true = less side padding, for tight table rows (the Import list).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppTheme.spaceSm : AppTheme.spaceMd,
        vertical: compact ? AppTheme.spaceXs : AppTheme.spaceXs + 1,
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppTheme.borderRadiusSm,
        border: Border.all(color: outline, width: AppTheme.borderMedium),
      ),
      // `mainAxisSize.min` = the row is only as wide as its content.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppTheme.iconSm, color: iconColor),
          SizedBox(width: compact ? AppTheme.spaceXs : AppTheme.spaceXs + 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: AppTheme.textColorPrimary),
          ),
        ],
      ),
    );
  }
}
