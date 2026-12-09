import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The round IN / OUT sign used in lists, the dashboard and the detail page.
///
/// AURORA look (the team's choice): IN is GREEN and OUT is RED again.
///   IN  = soft green circle + green outline + arrow pointing DOWN
///         ("it goes into the store")
///   OUT = soft red circle   + red outline   + arrow pointing UP
///         ("it leaves the store")
/// The arrow still tells the direction without colour, so the sign stays
/// readable for colour-blind people and on a dirty screen.
///
/// HOW to use it:   DirectionBadge(direction: tx.direction)
///                  DirectionBadge(direction: 'IN', size: AppTheme.badgeLg)
///
/// `StatelessWidget` = a widget with no changing data inside. It only draws
/// what you give it (direction + size), so it is cheap and safe to reuse.
class DirectionBadge extends StatelessWidget {
  const DirectionBadge({
    super.key,
    required this.direction,
    this.size = AppTheme.badgeMd,
    this.filled = true,
  });

  /// 'IN' or 'OUT' (the same strings the database already uses).
  final String direction;

  /// Diameter of the circle. Use AppTheme.badgeSm / badgeMd / badgeLg.
  final double size;

  /// true  = the soft green / red fill (lists).
  /// false = a white fill (used on top of the tinted number box on the
  ///         detail page, where a tinted circle would melt into the box).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final bool isIn = direction == 'IN';

    // `isIn ? a : b` = "if it is IN use a, otherwise use b".
    final Color ink = isIn ? AppTheme.successColor : AppTheme.errorColor;
    final Color soft = isIn
        ? AppTheme.successContainer
        : AppTheme.errorContainer;

    return Semantics(
      label: isIn ? 'IN' : 'OUT',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: AppTheme
              .borderRadiusMd, // use borderRadiusSm for the small 24-px ones
          color: filled ? soft : AppTheme.surfaceColor,
          border: Border.all(color: ink, width: AppTheme.borderMedium),
        ),
        child: Icon(
          isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
          size: size * 0.5,
          color: ink,
        ),
      ),
    );
  }
}
