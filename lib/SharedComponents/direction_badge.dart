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
///                  DirectionBadge(direction: tx.direction, onDark: true)
///                    (the white version, for a dark-green card)
///
/// `StatelessWidget` = a widget with no changing data inside. It only draws
/// what you give it (direction + size), so it is cheap and safe to reuse.
class DirectionBadge extends StatelessWidget {
  const DirectionBadge({
    super.key,
    required this.direction,
    this.size = AppTheme.badgeMd,
    this.onDark = false,
  });

  /// 'IN' or 'OUT' (the same strings the database already uses).
  final String direction;

  /// Diameter of the circle. Use AppTheme.badgeSm / badgeMd / badgeLg.
  final double size;

  /// true = draw it for a DARK-GREEN surface (the big card on the detail
  /// page): the same shapes, but in white. IN = a white filled circle with a
  /// dark-green arrow; OUT = a white outline with a white arrow.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final bool isIn = direction == 'IN';

    // The three colours the badge needs, for a light or a dark background.
    // `onDark ? a : b` = "if onDark use a, otherwise use b".
    final Color ink = onDark
        ? AppTheme.surfaceColor
        : AppTheme.textColorPrimary;
    final Color paper = onDark ? AppTheme.green800 : AppTheme.surfaceColor;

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
          // IN: filled with `ink`.  OUT: empty inside + a ring of `ink`.
          // (On a dark card the "empty inside" must stay see-through.)
          color: isIn
              ? ink
              : (onDark ? Colors.transparent : AppTheme.surfaceColor),
          border: isIn
              ? null
              : Border.all(color: ink, width: AppTheme.borderThick),
        ),
        child: Icon(
          isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
          // The arrow is half the circle, so it scales with `size`.
          size: size * 0.5,
          // IN: the arrow has the colour of the paper. OUT: the colour of ink.
          color: isIn ? paper : ink,
        ),
      ),
    );
  }
}
