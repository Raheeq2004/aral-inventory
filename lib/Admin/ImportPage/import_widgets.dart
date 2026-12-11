import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────
// Small reusable pieces of the Import page.
//
// RULES this file follows (the same as the other redesigned pages):
//   • every colour, size and radius comes from AppTheme (no raw numbers);
//   • green = brand / "this is selected"; colour never carries a meaning
//     alone: every status has a WORD and an ICON too;
//   • yellow is used ONLY for "waiting / offline" (the shared OfflineBanner);
//   • an error = red OUTLINE + red icon + DARK text (never a red fill).
// ─────────────────────────────────────────────────────────────────────────

/// White rounded box with a thin border = the "card" of the page.
class ImportCard extends StatelessWidget {
  // `const` constructor + `super.key`: Flutter can reuse this widget
  // instead of rebuilding it when nothing changed.
  const ImportCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTheme.spaceLg),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(
          color: AppTheme.borderColor,
          width: AppTheme.borderThin,
        ),
      ),
      child: child,
    );
  }
}

/// The result of one row: New / Exists / Error, as an OUTLINE chip.
///
///   New    → brand-green outline + plus icon
///   Exists → grey outline   + "equals" icon   (NOT yellow: yellow is
///                                              reserved for "pending")
///   Error  → red outline    + alert icon
///
/// The fill is white and the text is dark, exactly like the StatusChip of
/// the Staff and Transactions pages, so the whole app reads the same.
class ImportStatusChip extends StatelessWidget {
  const ImportStatusChip({super.key, required this.status});

  final ImportRowStatus status;

  @override
  Widget build(BuildContext context) {
    // A `switch` EXPRESSION that returns a record: (border, icon colour,
    // icon, word). Dart checks that every status is covered.
    final (
      Color border,
      Color iconColor,
      IconData icon,
      String word,
    ) = switch (status) {
      ImportRowStatus.newItem => (
        AppTheme.primaryColor,
        AppTheme.primaryColor,
        Icons.add_rounded,
        'New',
      ),
      ImportRowStatus.exists => (
        AppTheme.graphite300,
        AppTheme.textColorSecondary,
        Icons.drag_handle_rounded, // two lines = "equals"
        'Exists',
      ),
      ImportRowStatus.error => (
        AppTheme.errorColor,
        AppTheme.errorColor,
        Icons.error_outline_rounded,
        'Error',
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceSm,
        vertical: AppTheme.spaceXs,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusSm,
        border: Border.all(color: border, width: AppTheme.borderMedium),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min, // only as wide as icon + word
        children: [
          Icon(icon, size: AppTheme.iconSm, color: iconColor),
          const SizedBox(width: AppTheme.spaceXs),
          Text(
            word,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: AppTheme.textColorPrimary),
          ),
        ],
      ),
    );
  }
}

/// An ERROR message from the provider (unreadable file, saving failed...).
/// Red outline + red icon + dark text, the app's rule for errors.
///
/// The OFFLINE notice is not here any more: the page uses the shared
/// OfflineBanner (SharedComponents), the same yellow box as everywhere else.
class ImportBanner extends StatelessWidget {
  const ImportBanner({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(
          color: AppTheme.errorColor,
          width: AppTheme.borderMedium,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: AppTheme.iconMd,
            color: AppTheme.errorColor,
          ),
          const SizedBox(width: AppTheme.spaceMd),
          // Expanded → the text takes the rest of the row and wraps
          // (without it a long message would overflow the screen).
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppTheme.textColorPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// The 4 steps at the top: File · Check · Add · Labels.
///   done    → light-green circle with a ✓
///   current → SOLID dark-green circle with its number
///   later   → white circle with a grey ring
class ImportStepper extends StatelessWidget {
  const ImportStepper({super.key, required this.current});

  final ImportStep current;

  static const List<String> _labels = ['File', 'Check', 'Add', 'Labels'];

  @override
  Widget build(BuildContext context) {
    // An enum value knows its position: choose=0, check=1, added=2, labels=3.
    final currentIndex = current.index;

    return Container(
      // Compact: less height, so the screens below get more room.
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spaceLg,
        AppTheme.spaceMd,
        AppTheme.spaceLg,
        AppTheme.spaceSm,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _labels.length; i++)
            Expanded(
              child: _StepItem(
                number: i + 1,
                label: _labels[i],
                isDone: i < currentIndex,
                isActive: i == currentIndex,
                isLast: i == _labels.length - 1,
              ),
            ),
        ],
      ),
    );
  }
}

class _StepItem extends StatelessWidget {
  const _StepItem({
    required this.number,
    required this.label,
    required this.isDone,
    required this.isActive,
    required this.isLast,
  });

  final int number;
  final String label;
  final bool isDone;
  final bool isActive;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // The three looks of the box, picked once.
    final Color fill = isActive
        ? AppTheme.primaryColor
        : isDone
        ? AppTheme.secondaryContainer
        : AppTheme.surfaceColor;
    final Color numberColor = isActive
        ? Colors.white
        : AppTheme.textColorSecondary;

    // AURORA: every step is CENTERED in its own quarter of the row, with its
    // label centered under it. Before, the box sat at the left edge of its
    // quarter, so the whole bar looked pushed to the left.
    //
    // LayoutBuilder tells us how wide this quarter is, so we can draw the
    // line from the CENTER of this step to the CENTER of the next one.
    return LayoutBuilder(
      builder: (context, box) {
        final double quarter = box.maxWidth;
        const double size = AppTheme.iconLg; // the step box (width = height)
        const double gap = AppTheme.spaceSm; // space between box and line

        return Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: quarter,
              height: size,
              // Stack = put things on top of each other. `Clip.none` lets
              // the line reach into the next quarter without being cut.
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // The line to the next step (the last step has none).
                  // It starts just after this box and stops just before
                  // the next box: one `quarter` further to the right.
                  if (!isLast)
                    Positioned(
                      left: quarter / 2 + size / 2 + gap,
                      width: quarter - size - 2 * gap,
                      top: (size - AppTheme.borderThick) / 2,
                      height: AppTheme.borderThick,
                      child: ColoredBox(
                        color: isDone
                            ? AppTheme.primaryColor
                            : AppTheme.borderColor,
                      ),
                    ),
                  // The step box itself.
                  Container(
                    width: size,
                    height: size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: AppTheme.borderRadiusMd,
                      // a grey ring only for the steps still to come
                      border: (isDone || isActive)
                          ? null
                          : Border.all(
                              color: AppTheme.graphite300,
                              width: AppTheme.borderMedium,
                            ),
                    ),
                    child: isDone
                        ? const Icon(
                            Icons.check_rounded,
                            size: AppTheme.iconSm,
                            color: AppTheme.onSecondaryContainer,
                          )
                        : Text(
                            '$number',
                            style: text.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: numberColor,
                            ),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.spaceXs),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: text.bodySmall?.copyWith(
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isActive
                    ? AppTheme.textColorPrimary
                    : AppTheme.textColorSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Draws a DASHED rounded border around [child] (the upload box).
/// Flutter has no dashed border built in, so we paint it ourselves.
class DashedBorderBox extends StatelessWidget {
  const DashedBorderBox({
    super.key,
    required this.child,
    this.color = AppTheme.primaryColor,
    this.radius = AppTheme.radiusMd,
  });

  final Widget child;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // CustomPaint = "draw something extra behind my child".
    return CustomPaint(
      painter: _DashedRRectPainter(color: color, radius: radius),
      child: child,
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  // Dash pattern: draw 8 px, skip 6 px.
  static const double _dash = 8;
  static const double _gap = 6;

  @override
  void paint(Canvas canvas, Size size) {
    // Inset by half the line width so the line is not cut at the edges.
    const inset = AppTheme.borderThick / 2;
    final rect =
        const Offset(inset, inset) &
        Size(
          size.width - AppTheme.borderThick,
          size.height - AppTheme.borderThick,
        );
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppTheme.borderThick;

    // A Path can be measured. We walk along it and draw a dash, skip a gap...
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + _dash), paint);
        distance += _dash + _gap;
      }
    }
  }

  // Repaint only when the colour or radius really changed.
  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) =>
      old.color != color || old.radius != radius;
}