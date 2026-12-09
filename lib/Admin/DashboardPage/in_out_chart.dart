// =====================================================================
// ARAL Inventory – the IN / OUT bar chart of the Dashboard
// =====================================================================
//
// WHAT you see: for every bar group (hour / day / week) a DARK bar = IN and
// a LIGHT grey bar = OUT, a pale band behind the latest group and a small
// dark bubble above it ("+151  −20").
//
// WHY it is drawn by hand (CustomPainter) and not with a chart package:
//   • one more package = one more thing to update and to break;
//   • the chart is tiny (two bar types), and we need the exact look of our
//     theme (no package gives that without a lot of settings).
//
// WHY the colours are NOT green/red here:
//   Decision A: IN/OUT are told apart by dark / light, never by green/red.
//   Green and red appear only on the signed numbers (+151, −20).
// =====================================================================

import 'dart:math' as math;

import 'package:aral_project/Admin/DashboardPage/dashboard_stats.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

/// The chart widget. Give it a [DashSummary]; it draws and animates it.
class InOutChart extends StatelessWidget {
  const InOutChart({super.key, required this.summary, this.height = 180});

  final DashSummary summary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // `Semantics` = what the screen reader (TalkBack) says. A chart is just
    // pixels to it, so we say the important numbers in words.
    final String spoken =
        '${summary.rangeLabel}. In ${summary.inTotal}, '
        'out ${summary.outTotal}.';

    // The "reduce motion" setting of the phone: draw the bars at once.
    final bool still = MediaQuery.disableAnimationsOf(context);

    // TweenAnimationBuilder = "animate from 0 to 1 once, then call builder
    // with the current number on every frame". Because `key` contains the
    // period, picking Today / Week / Month builds a NEW one, so the bars grow
    // again. Pulling to refresh keeps the same key, so nothing replays.
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        key: ValueKey<DashPeriod>(summary.period),
        tween: Tween<double>(begin: 0, end: 1),
        duration: still ? Duration.zero : AppTheme.durSlow,
        curve: AppTheme.easeEnter,
        builder: (context, t, _) {
          return CustomPaint(
            size: Size(double.infinity, height),
            painter: _InOutPainter(
              buckets: summary.buckets,
              highlight: summary.highlight,
              t: t,
              labelStyle: text.bodySmall!,
              tipStyle: text.labelLarge!,
            ),
          );
        },
      ),
    );
  }
}

/// The small legend under the chart: ■ In  ■ Out.
class InOutLegend extends StatelessWidget {
  const InOutLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final TextStyle? style = Theme.of(context).textTheme.bodySmall;
    Widget item(Color color, String word) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: AppTheme.spaceSm - 2),
        Text(word, style: style),
      ],
    );
    return Row(
      children: [
        item(_InOutPainter.inColor, 'In'),
        const SizedBox(width: AppTheme.spaceLg),
        item(_InOutPainter.outColor, 'Out'),
      ],
    );
  }
}

/// The painter. `CustomPainter` gives us a Canvas (a blank sheet) and its
/// size; we draw lines, rounded rectangles and text on it.
class _InOutPainter extends CustomPainter {
  _InOutPainter({
    required this.buckets,
    required this.highlight,
    required this.t,
    required this.labelStyle,
    required this.tipStyle,
  });

  // AURORA: In = the bright logo green, Out = a soft red.
  static const Color inColor = AppTheme.accentColor;
  static const Color outColor = AppTheme.errorSoft;

  final List<DashBucket> buckets;
  final int highlight;

  /// Animation progress 0 → 1: the bars grow from the baseline.
  final double t;
  final TextStyle labelStyle;
  final TextStyle tipStyle;

  @override
  void paint(Canvas canvas, Size size) {
    // ---- the free space ------------------------------------------------
    const double labelBand = 24; // room under the bars for the labels
    const double topBand = 40; //   room above the bars for the bubble
    final double base = size.height - labelBand; // y of the zero line
    final double plotH = base - topBand; //          height of the tallest bar
    final int n = buckets.length;
    final double groupW = size.width / n;
    final double barW = math.min(14.0, groupW * 0.28);

    // The tallest bar fills the plot. `max(.., 1)` avoids dividing by zero
    // when every number is 0.
    int biggest = 1;
    for (final DashBucket b in buckets) {
      biggest = math.max(biggest, math.max(b.inQty, b.outQty));
    }

    // ---- 1) three hairlines: 0, half, full -----------------------------
    final Paint grid = Paint()
      ..color = AppTheme.borderColor
      ..strokeWidth = 1;
    for (final double f in const [0.0, 0.5, 1.0]) {
      final double y = base - f * plotH;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // ---- 2) the pale band behind the highlighted group -----------------
    final Rect bandRect = Rect.fromLTRB(
      highlight * groupW + 3,
      topBand - 10,
      (highlight + 1) * groupW - 3,
      base + 4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        bandRect,
        const Radius.circular(AppTheme.radiusMd),
      ),
      Paint()..color = AppTheme.secondaryContainer,
    );

    // ---- 3) the bars ---------------------------------------------------
    for (int i = 0; i < n; i++) {
      final double centre = i * groupW + groupW / 2;
      _bar(
        canvas,
        centre - barW - 1,
        barW,
        base,
        buckets[i].inQty,
        biggest,
        plotH,
        inColor,
      );
      _bar(
        canvas,
        centre + 1,
        barW,
        base,
        buckets[i].outQty,
        biggest,
        plotH,
        outColor,
      );

      // ---- 4) the label under the group ------------------------------
      final bool isHi = i == highlight;
      final TextPainter label = TextPainter(
        text: TextSpan(
          text: buckets[i].label,
          style: isHi
              ? labelStyle.copyWith(
                  color: AppTheme.textColorPrimary,
                  fontWeight: FontWeight.w600,
                )
              : labelStyle,
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: groupW);
      label.paint(canvas, Offset(centre - label.width / 2, base + 8));
    }

    // ---- 5) the bubble above the highlighted group ---------------------
    final DashBucket hi = buckets[highlight];
    final NumberFormat numbers = NumberFormat.decimalPattern();
    final TextPainter tip = TextPainter(
      text: TextSpan(
        text: '+${numbers.format(hi.inQty)}   −${numbers.format(hi.outQty)}',
        style: tipStyle.copyWith(
          color: AppTheme.surfaceColor.withValues(alpha: t),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final double bubbleW = tip.width + AppTheme.spaceXl;
    const double bubbleH = 26;
    final double hiCentre = highlight * groupW + groupW / 2;
    // `clamp` keeps the bubble inside the chart at the left/right edges.
    final double bubbleX = (hiCentre - bubbleW / 2).clamp(
      0.0,
      math.max(0.0, size.width - bubbleW),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(bubbleX, 2, bubbleW, bubbleH),
        const Radius.circular(AppTheme.radiusSm),
      ),
      Paint()..color = AppTheme.primaryColor.withValues(alpha: t),
    );
    tip.paint(
      canvas,
      Offset(bubbleX + AppTheme.spaceMd, 2 + (bubbleH - tip.height) / 2),
    );
  }

  /// One bar: rounded on the TOP corners, flat on the baseline.
  void _bar(
    Canvas canvas,
    double left,
    double width,
    double base,
    int value,
    int biggest,
    double plotH,
    Color color,
  ) {
    if (value <= 0) return;
    // At least 3 px so a very small number is still visible.
    final double full = math.max(3.0, value / biggest * plotH);
    final double h = full * t; // `t` makes it grow
    const Radius r = Radius.circular(3);
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        left,
        base - h,
        left + width,
        base,
        topLeft: r,
        topRight: r,
      ),
      Paint()..color = color,
    );
  }

  // Repaint only when something really changed (cheap: a few numbers).
  @override
  bool shouldRepaint(_InOutPainter old) =>
      old.t != t ||
      old.highlight != highlight ||
      old.labelStyle != labelStyle ||
      !listEquals(old.buckets, buckets);
}
