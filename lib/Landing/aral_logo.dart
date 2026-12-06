import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The ARAL triangle logo, DRAWN IN CODE (not an image file).
///
/// WHY drawn and not a PNG?
///   The only logo file we have is 148 px wide. On a phone screen it would
///   look blurry. A drawing made of lines and curves is sharp at ANY size,
///   weighs almost nothing, and lets us change the stripe colour (dark
///   stripes on a light background, white stripes on a dark one).
///
/// HOW to use it:
///   AralLogo(size: 80)                                  // light background
///   AralLogo(size: 190, stripeColor: AppTheme.surfaceColor) // dark background
///
/// `StatelessWidget` + `CustomPaint`: CustomPaint gives us a blank canvas and
/// a "painter" object that draws on it with shapes (Path, Rect, ...).
class AralLogo extends StatelessWidget {
  const AralLogo({
    super.key,
    required this.size,
    this.stripeColor = AppTheme.graphite700,
    this.greenColor = AppTheme.accentColor,
  });

  /// Width AND height (the logo is square).
  final double size;

  /// Colour of the 9 horizontal bars at the bottom-left of the "A".
  final Color stripeColor;

  /// Colour of the green shape.
  final Color greenColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ARAL logo',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _AralLogoPainter(stripeColor, greenColor)),
      ),
    );
  }
}

class _AralLogoPainter extends CustomPainter {
  _AralLogoPainter(this.stripeColor, this.greenColor);

  final Color stripeColor;
  final Color greenColor;

  @override
  void paint(Canvas canvas, Size size) {
    // The drawing was traced on a 385 × 385 grid whose top-left corner is
    // (190, 168). We shrink / grow that grid to whatever size we were given
    // (`scale`) and slide it to the corner (`translate`).
    canvas.scale(size.width / 385, size.height / 385);
    canvas.translate(-190, -168);

    // 1) The GREEN shape: a rounded peak with a straight right edge.
    //    moveTo = start here · lineTo = straight line to here
    //    cubicTo = a smooth curve (two "handle" points, then the end point)
    final Path green = Path()
      ..moveTo(268, 366)
      ..lineTo(345, 205)
      ..cubicTo(355, 182, 368, 173, 380, 173)
      ..cubicTo(395, 173, 408, 185, 418, 207)
      ..lineTo(568, 545)
      ..lineTo(435, 545)
      ..lineTo(358, 372)
      ..lineTo(268, 372)
      ..close();
    canvas.drawPath(green, Paint()..color = greenColor);

    // 2) The STRIPES: 9 bars, drawn only INSIDE the lower-left leg of the
    //    "A". `clipPath` = "everything drawn after this is cut to this
    //    shape", so we can draw long bars and let the shape trim them.
    final Path leg = Path()
      ..moveTo(262, 372)
      ..lineTo(358, 372)
      ..lineTo(435, 545)
      ..lineTo(340, 545)
      ..lineTo(308, 495) // the little notch in the middle of the "A"
      ..lineTo(278, 545)
      ..lineTo(195, 545)
      ..close();

    canvas.save();
    canvas.clipPath(leg);
    final Paint bar = Paint()..color = stripeColor;
    for (var i = 0; i < 9; i++) {
      canvas.drawRect(Rect.fromLTWH(190, 373 + 20.0 * i, 260, 10), bar);
    }
    canvas.restore();
  }

  // The painter redraws only if a colour changed.
  @override
  bool shouldRepaint(_AralLogoPainter old) =>
      old.stripeColor != stripeColor || old.greenColor != greenColor;
}