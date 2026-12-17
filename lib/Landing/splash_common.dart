import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────
// Small pieces used by the splash screen (kept apart so the splash file
// itself stays short and readable).
// ─────────────────────────────────────────────────────────────────────────

/// ▶ FOR TESTING THE DESIGN.
/// true  → the splash ALWAYS waits for a button, even if you are signed in.
///         (Tapping "Get started" then goes straight to your home screen.)
/// false → the real behaviour: a signed-in user is taken in automatically.
/// Set it to false before the final version.
const bool kAlwaysShowSplashButtons = false;

/// true  → the glow breathes and the scanner line sweeps over the logo and
///         text while this screen is open (stops by itself when it closes).
/// false → only the opening animation, then everything stands still.
/// If the phone has "reduce motion" on, it is off no matter what.
const bool kAmbientMotion = true;

/// true  → show the scanner line.
/// false → keep only the breathing glow (calmer).
const bool kScanSweep = true;

/// How wide the gap between the letters of "ARAL" is, as a fraction of the
/// font size. Tighter than before so the heavy letters feel solid.
const double kWordmarkTracking = 0.16;

/// The big "ARAL" letters: the BRAND wordmark, not normal text, so it has its
/// own weight and spacing (to move into theme.dart when the final logo file
/// arrives).
///   w900 = the heaviest weight ("black"): much bolder than before (w800).
TextStyle wordmarkStyle(BuildContext context, Color color, {double size = 44}) {
  return Theme.of(context).textTheme.displayLarge!.copyWith(
    fontSize: size,
    fontWeight: FontWeight.w900,
    letterSpacing: size * kWordmarkTracking,
    height: 1,
    color: color,
  );
}

/// "—— INVENTORY ——": a light, widely spaced word with a thin line on each
/// side. The lines FADE OUT towards the edges, which looks finer than a
/// plain line.
class HairlineTitle extends StatelessWidget {
  const HairlineTitle({
    super.key,
    required this.text,
    required this.textColor,
    required this.lineColor,
    this.letterSpacing = 9,
  });

  final String text;
  final Color textColor;
  final Color lineColor;
  final double letterSpacing;

  @override
  Widget build(BuildContext context) {
    // One line = a thin box filled with a gradient: clear → colour.
    // The clear end is always on the OUTER side (left line: left end).
    Widget line({required bool leftSide}) {
      final Color clear = lineColor.withValues(alpha: 0.0);
      return Container(
        width: 44,
        height: AppTheme.borderThin,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: leftSide ? [clear, lineColor] : [lineColor, clear],
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        line(leftSide: true),
        const SizedBox(width: AppTheme.spaceLg),
        // The last letter has spacing AFTER it too, so we add the same
        // amount on the left to keep the word truly centred.
        Padding(
          padding: EdgeInsets.only(left: letterSpacing),
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w300, // light: the contrast with bold ARAL
              letterSpacing: letterSpacing,
              color: textColor,
            ),
          ),
        ),
        const SizedBox(width: AppTheme.spaceLg),
        line(leftSide: false),
      ],
    );
  }
}

/// The big round-ended button of the splash screen.
///   background set → solid colour (Get started)
///   outline set    → thin outline (Log in)
class SplashPillButton extends StatelessWidget {
  const SplashPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.foreground,
    this.background,
    this.outline,
    this.showArrow = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color foreground;
  final Color? background; // null → transparent
  final Color? outline; // null → no outline
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    final TextStyle? text = Theme.of(context).textTheme.titleMedium;

    return SizedBox(
      width: double.infinity,
      height: AppTheme.controlHeight + AppTheme.spaceSm,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: background ?? Colors.transparent,
          foregroundColor: foreground,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: AppTheme.borderRadiusSm,
            side: outline == null
                ? BorderSide.none
                : BorderSide(color: outline!, width: AppTheme.borderMedium),
          ),
          textStyle: text,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label),
            if (showArrow) ...[
              const SizedBox(width: AppTheme.spaceSm + 2),
              const Icon(Icons.arrow_forward_rounded, size: AppTheme.iconMd),
            ],
          ],
        ),
      ),
    );
  }
}
