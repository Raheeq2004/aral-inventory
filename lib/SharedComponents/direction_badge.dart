import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The round IN / OUT sign used in lists, the dashboard and the detail page.
///
/// WHY it looks like this (design decision A):
///   IN  = SOLID dark circle + arrow pointing DOWN  ("it goes into the store")
///   OUT = OUTLINED circle    + arrow pointing UP    ("it leaves the store")
/// The two are told apart by SHAPE (filled vs outline) and by the arrow,
/// never by green/red. So the sign is readable on a dirty screen, in a dim
/// warehouse, and for colour-blind people.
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
  });

  /// 'IN' or 'OUT' (the same strings the database already uses).
  final String direction;

  /// Diameter of the circle. Use AppTheme.badgeSm / badgeMd / badgeLg.
  final double size;

  @override
  Widget build(BuildContext context) {
    final bool isIn = direction == 'IN';

    // `Semantics` = what a screen reader (TalkBack) says out loud.
    // `excludeSemantics: true` = ignore the icon inside, say only this label.
    return Semantics(
      label: isIn ? 'IN' : 'OUT',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // IN: filled dark.  OUT: white inside + a dark ring.
          color: isIn ? AppTheme.textColorPrimary : AppTheme.surfaceColor,
          border: isIn
              ? null
              : Border.all(
                  color: AppTheme.textColorPrimary,
                  width: AppTheme.borderThick,
                ),
        ),
        child: Icon(
          isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
          // The arrow is half the circle, so it scales with `size`.
          size: size * 0.5,
          color: isIn ? AppTheme.surfaceColor : AppTheme.textColorPrimary,
        ),
      ),
    );
  }
}