import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// =====================================================================
// The "PRODUCT" and "LOCATION" summary used by Steps 2 and 3.
//
//   SummaryInfoRow   → ONE line: green icon square + small label + title
//                      + grey subtitle. It has no box of its own.
//   SummaryInfoPanel → a white box with thin lines that holds 1 or more rows
//                      (Step 3 puts Product + Location in ONE box).
//   SummaryInfoCard  → a box with a single row (Step 2 shows only the
//                      product). Same name and parameters as before, so
//                      Step 2 keeps working.
//
// No green "tick" circles any more: the step bar already says which steps
// are done, so the ticks only added more green.
// =====================================================================

class SummaryInfoRow extends StatelessWidget {
  const SummaryInfoRow({
    super.key,
    required this.icon,
    required this.categoryLabel,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String categoryLabel; // "PRODUCT" / "LOCATION"
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    // The text styles come from the theme (theme.dart), not typed by hand.
    final TextTheme text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      child: Row(
        children: [
          // Light-green square + green icon: the same "icon tile" as the
          // side menu, so the app speaks one visual language.
          Container(
            width: AppTheme.badgeMd - AppTheme.spaceXs, // 40
            height: AppTheme.badgeMd - AppTheme.spaceXs,
            decoration: const BoxDecoration(
              color: AppTheme.secondaryContainer, // green50
              borderRadius: AppTheme.borderRadiusSm,
            ),
            child: Icon(
              icon,
              color: AppTheme.primaryColor,
              size: AppTheme.iconMd,
            ),
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The label is grey now (it was green): green is kept for
                // things you can tap or that are selected.
                Text(
                  categoryLabel,
                  style: text.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(title, style: text.titleMedium),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: text.bodySmall),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A white box that holds one or more [SummaryInfoRow]s, with a thin line
/// between them.
class SummaryInfoPanel extends StatelessWidget {
  const SummaryInfoPanel({super.key, required this.rows});

  final List<SummaryInfoRow> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(
          color: AppTheme.borderColor,
          width: AppTheme.borderThin,
        ),
      ),
      child: Column(
        children: [
          // A line is drawn BEFORE every row except the first one.
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            rows[i],
          ],
        ],
      ),
    );
  }
}

/// A box with ONE row (used by Step 2 for the product).
class SummaryInfoCard extends StatelessWidget {
  const SummaryInfoCard({
    super.key,
    required this.icon,
    required this.categoryLabel,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String categoryLabel;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return SummaryInfoPanel(
      rows: [
        SummaryInfoRow(
          icon: icon,
          categoryLabel: categoryLabel,
          title: title,
          subtitle: subtitle,
        ),
      ],
    );
  }
}
