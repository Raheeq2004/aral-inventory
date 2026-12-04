import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 4a: small reusable pieces of the Import page.
// Every colour comes from AppTheme, so when the theme changes (the new
// graphite + green palette) this page changes with it.
// ─────────────────────────────────────────────────────────────────────────

/// White rounded box with a thin border = the "card" of the page.
class ImportCard extends StatelessWidget {
  // `const` constructor + `super.key`: Flutter can reuse this widget
  // instead of rebuilding it when nothing changed.
  const ImportCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: child,
    );
  }
}

/// A small rounded label: "New", "Exists", "Error", column names...
class ImportChip extends StatelessWidget {
  const ImportChip({
    super.key,
    required this.text,
    required this.background,
    required this.foreground,
    this.bordered = false,
    this.bold = false,
  });

  final String text;
  final Color background;
  final Color foreground;
  final bool bordered; // true → thin outline (for optional column names)
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999), // fully round ends
        border: bordered ? Border.all(color: AppTheme.borderColor) : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          height: 18 / 13,
          fontWeight: bold ? FontWeight.w500 : FontWeight.w400,
          color: foreground,
        ),
      ),
    );
  }
}

enum ImportBannerKind { warning, error }

/// A message box with an icon: offline warning, or an error from the provider.
class ImportBanner extends StatelessWidget {
  const ImportBanner({
    super.key,
    required this.kind,
    required this.text,
    this.icon,
  });

  final ImportBannerKind kind;
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isError = kind == ImportBannerKind.error;
    final background = isError
        ? AppTheme.errorContainer
        : AppTheme.warningContainer;
    final foreground = isError ? AppTheme.errorColor : AppTheme.warningColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: isError ? null : Border.all(color: AppTheme.warningBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ?? (isError ? Icons.error_outline_rounded : Icons.info_outline_rounded),
            size: 20,
            color: foreground,
          ),
          const SizedBox(width: 10),
          // Expanded → the text takes the rest of the row and wraps
          // (without it a long message would overflow the screen).
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14, height: 20 / 14, color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// The 4 steps at the top: File · Check · Add · Labels.
/// Done steps show a ✓, the current one is orange, the rest are grey.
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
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
    final Color circleColor = isDone
        ? AppTheme.primaryColor
        : isActive
        ? AppTheme.secondaryColor
        : AppTheme.surfaceColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: circleColor,
                shape: BoxShape.circle,
                // grey ring only for the steps still to come
                border: (isDone || isActive)
                    ? null
                    : Border.all(color: AppTheme.borderColor, width: 1.5),
              ),
              child: isDone
                  ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                  : Text(
                      '$number',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isActive
                            ? Colors.white
                            : AppTheme.textColorSecondary,
                      ),
                    ),
            ),
            // The line to the next step (the last step has none).
            if (!isLast)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  color: isDone ? AppTheme.primaryColor : AppTheme.borderColor,
                ),
              ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            height: 14 / 11,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
            color: isActive
                ? AppTheme.textColorPrimary
                : AppTheme.textColorSecondary,
          ),
        ),
      ],
    );
  }
}

/// Draws a DASHED rounded border around [child] (the upload box).
/// Flutter has no dashed border built in, so we paint it ourselves.
class DashedBorderBox extends StatelessWidget {
  const DashedBorderBox({
    super.key,
    required this.child,
    required this.color,
    this.radius = 20,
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

  @override
  void paint(Canvas canvas, Size size) {
    // Inset by 1px so the 2px line is not cut at the edges.
    final rect = Offset(1, 1) & Size(size.width - 2, size.height - 2);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    // A Path can be measured. We walk along it and draw 8px, skip 6px, ...
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 8), paint);
        distance += 14;
      }
    }
  }

  // Repaint only when the colour or radius really changed.
  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) =>
      old.color != color || old.radius != radius;
}