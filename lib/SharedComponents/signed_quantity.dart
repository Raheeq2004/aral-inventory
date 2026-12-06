import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The four statuses a chip can show.
/// `enum` = a fixed list of allowed values, so nobody can type a wrong one.
enum StatusKind {
  active, // staff member can sign in
  inactive, // staff member is switched off / declined
  pending, // waiting for an admin
  reversed, // a transaction that was cancelled by a reversal
}

/// A small pill with an ICON + a WORD + a coloured OUTLINE.
///
/// Decision A: colour lives on the border and the icon only; the fill is
/// white (or pale yellow for Pending) and the text is always dark. The word
/// and icon mean the chip works without colour too.
///
///   active   → forest-green outline + check
///   inactive → red outline + cross
///   pending  → yellow fill + yellow outline + clock
///   reversed → grey outline + undo arrow
///
/// HOW to use it:   StatusChip(kind: StatusKind.active)
///                  StatusChip(kind: StatusKind.pending, label: 'Waiting')
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.kind, this.label});

  final StatusKind kind;

  /// Override the default word (Active / Inactive / Pending / Reversed).
  final String? label;

  @override
  Widget build(BuildContext context) {
    // A Dart 3 "record + switch expression": one switch returns all the
    // pieces (fill, outline, icon colour, icon, default word) at once.
    final (Color fill, Color outline, Color iconColor, IconData icon, String word) =
        switch (kind) {
          StatusKind.active => (
            AppTheme.surfaceColor,
            AppTheme.successColor,
            AppTheme.successColor,
            Icons.check_rounded,
            'Active',
          ),
          StatusKind.inactive => (
            AppTheme.surfaceColor,
            AppTheme.errorColor,
            AppTheme.errorColor,
            Icons.close_rounded,
            'Inactive',
          ),
          StatusKind.pending => (
            AppTheme.warningContainer,
            AppTheme.warningBorder,
            AppTheme.warningColor,
            Icons.schedule_rounded,
            'Pending',
          ),
          StatusKind.reversed => (
            AppTheme.surfaceColor,
            AppTheme.greyColor,
            AppTheme.textColorSecondary,
            Icons.undo_rounded,
            'Reversed',
          ),
        };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMd,
        vertical: AppTheme.spaceXs + 1,
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppTheme.borderRadiusFull,
        border: Border.all(color: outline, width: AppTheme.borderMedium),
      ),
      // `mainAxisSize.min` = the row is only as wide as its content.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppTheme.iconSm, color: iconColor),
          const SizedBox(width: AppTheme.spaceXs + 2),
          Text(
            label ?? word,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppTheme.textColorPrimary,
            ),
          ),
        ],
      ),
    );
  }
}