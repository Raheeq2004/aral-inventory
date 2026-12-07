import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────
// SMALL SHARED PIECES OF THE REPORTS PAGE
//   ReportChip   – a choice chip used inside the filter sheets
//   ExportBar    – the bar PINNED at the bottom of the page ("4 rows ready"
//                  on the left, the Export button on the right)
//   ReportButton – the main button of every sheet ("Show 19 rows", "Done")
//   ExpandPill   – the "+46 more" / "Show fewer" pill of the item lists
//
// Colours, sizes and fonts all come from AppTheme / the text theme, so when
// the theme changes these pieces change with it.
// ─────────────────────────────────────────────────────────────────────────

/// A choice chip: white with a thin border; selected = soft green fill and
/// a green border.
class ReportChip extends StatelessWidget {
  const ReportChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppTheme.secondaryContainer,
      backgroundColor: AppTheme.surfaceColor,
      shape: const StadiumBorder(),
      side: BorderSide(
        color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
        width: selected ? AppTheme.borderMedium : AppTheme.borderThin,
      ),
      labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: selected
            ? AppTheme.onSecondaryContainer
            : AppTheme.textColorPrimary,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// The bar pinned at the bottom of the Reports page (design "summary bar").
///
/// Left:  what you are about to download  ("4 rows ready · Excel file").
/// Right: the Export button, DARK (graphite) on purpose. The bottom
///        navigation bar below it is already green, and two green blocks
///        right next to each other looked heavy.
///
/// While [busy] the button shows a spinner and ignores taps.
class ExportBar extends StatelessWidget {
  const ExportBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.busy,
    required this.onPressed,
  });

  final String title;
  final String subtitle;
  final bool enabled;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Material(
      color: AppTheme.surfaceColor,
      // a thin line on top separates the bar from the scrolling content
      shape: const Border(top: BorderSide(color: AppTheme.borderColor)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceLg,
          vertical: AppTheme.spaceMd,
        ),
        child: Row(
          children: [
            Expanded(
              // liveRegion: a screen reader announces the new row count
              // every time the filters change it.
              child: Semantics(
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppTheme.spaceMd),
            FilledButton.icon(
              // busy: look normal, but do nothing when tapped
              onPressed: busy ? () {} : (enabled ? onPressed : null),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.textColorPrimary,
                foregroundColor: AppTheme.surfaceColor,
                shape: const StadiumBorder(),
              ),
              icon: busy
                  ? const SizedBox(
                      width: AppTheme.iconSm,
                      height: AppTheme.iconSm,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.surfaceColor,
                      ),
                    )
                  : const Icon(Icons.download_rounded, size: AppTheme.iconMd),
              label: Text(busy ? 'Exporting…' : 'Export'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The main button of every sheet ("Show 19 rows", "Apply", "Done").
/// It is the theme's normal FilledButton, so it matches the other pages.
class ReportButton extends StatelessWidget {
  const ReportButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppTheme.controlHeight,
      child: FilledButton(onPressed: onPressed, child: Text(label)),
    );
  }
}

/// The "+46 more" / "Show fewer" pill of the family chips.
/// Normal = light green (opens). [strong] = solid dark green, full strength,
/// so the way back out of a long list is impossible to miss.
class ExpandPill extends StatelessWidget {
  const ExpandPill({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.strong = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final bg = strong ? AppTheme.primaryColor : AppTheme.primaryContainer;
    final fg = strong ? AppTheme.surfaceColor : AppTheme.onPrimaryContainer;
    return Material(
      color: bg,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppTheme.spaceLg,
            vertical: strong ? AppTheme.spaceMd : AppTheme.spaceSm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: fg),
              ),
              const SizedBox(width: AppTheme.spaceXs),
              Icon(icon, size: AppTheme.iconMd, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}