import 'package:aral_project/Landing/aral_logo.dart';
import 'package:aral_project/Landing/splash_common.dart';
import 'package:aral_project/SharedComponents/staged_reveal.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// THE SPLASH SCREEN · "Graphite glow" (dark)
///
/// Near-black page, a big white-and-green logo lit by a green glow, a thin
/// green line under it, and a soft band of light sliding slowly over the
/// background.
///
/// OPENING (2.7 s, once). The parts appear ONE AFTER ANOTHER:
///   logo → ARAL → INVENTORY → slogan → Get started → Log in
/// (the timings are in the `_Timing` list below: change a number to speed up
/// or slow down one part).
///
/// AMBIENT (12 s cycle, only while this screen is open):
///   • the glow behind the logo slowly brightens and dims ("breathes")
///   • a thick green "scanner" line sweeps down and up over the logo, the
///     name and the slogan only (never over the buttons)
///   • both stop by themselves when the screen is left (dispose)
///
/// `onGetStarted == null` → the user is already signed in: buttons hidden.
class SplashGraphite extends StatefulWidget {
  const SplashGraphite({
    super.key,
    required this.onGetStarted,
    required this.onLogin,
  });

  final VoidCallback? onGetStarted;
  final VoidCallback? onLogin;

  @override
  State<SplashGraphite> createState() => _SplashGraphiteState();
}

/// When each part appears, in milliseconds from the start of the opening.
/// ~300 ms between the brand parts, each taking ~600 ms to fade in.
/// The two buttons are slower: 1000 ms each, 350 ms apart.
class _Timing {
  static const RevealTimeline timeline = RevealTimeline(2700);

  static const int logo = 0;
  static const int name = 300;
  static const int inventory = 600;
  static const int slogan = 900;
  static const int getStarted = 1300;
  static const int logIn = 1650;

  /// How long ONE brand part takes to fade in.
  static const int part = 600;

  /// How long ONE button takes to fade in (slower = more elegant).
  static const int button = 1000;

  /// The scanner fades in right after the slogan has arrived.
  static const int scannerFrom = 1500;
  static const int scannerTo = 2100;
}

class _SplashGraphiteState extends State<SplashGraphite>
    with TickerProviderStateMixin {
  // TickerProviderStateMixin = lets this State own animation controllers
  // (it gives them a "ticker" that fires once per screen frame).
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: _Timing.timeline.duration,
  );
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: AppTheme.durAmbient,
  );
  // The scanner is quicker than the glow: one sweep down takes 3.4 s.
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  );

  bool _started = false;
  bool _animate = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return; // run only the first time
    _started = true;

    // The phone's "reduce motion" accessibility setting.
    _animate = !MediaQuery.disableAnimationsOf(context);
    if (_animate) {
      _intro.forward();
      // repeat(reverse: true) = 0→1, then 1→0, forever (until dispose).
      if (kAmbientMotion) {
        _ambient.repeat(reverse: true);
        _scan.repeat(reverse: true);
      }
    } else {
      _intro.value = 1.0; // jump to the end: everything visible at once
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _ambient.dispose();
    _scan.dispose();
    super.dispose();
  }

  /// Shortcut so every part below reads the same way.
  Widget _reveal({
    required int startMs,
    required Widget child,
    int durationMs = _Timing.part,
    double rise = AppTheme.spaceLg,
  }) {
    return StagedReveal.ms(
      animation: _intro,
      timeline: _Timing.timeline,
      startMs: startMs,
      durationMs: durationMs,
      rise: rise,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool hasButtons = widget.onGetStarted != null;

    // The logo shrinks a little on short phones so nothing overflows.
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double logoSize = (screenHeight * 0.24).clamp(120.0, 190.0);

    // Light status-bar icons, because this page is dark.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.graphite900,
        body: Stack(
          children: [
            // Faint horizontal lines at the bottom: an echo of the stripes in
            // the logo. They fade out towards the top.
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 300,
              child: IgnorePointer(
                child: CustomPaint(painter: _StripesPainter()),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  // ── The brand block, centred in all the space above the
                  //    buttons (Expanded + Center).
                  Expanded(
                    child: Center(
                      // Stack = widgets on top of each other. The brand block
                      // is the bottom layer; the scanner floats over it.
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Full width, so the scanner line spans the screen.
                          SizedBox(
                            width: double.infinity,
                            child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 1 · Logo + glow
                          _reveal(
                            startMs: _Timing.logo,
                            durationMs: 800,
                            rise: AppTheme.spaceXl,
                            child: _GlowingLogo(size: logoSize, breath: _ambient),
                          ),

                          const SizedBox(height: AppTheme.space2xl),

                          // 2 · ARAL (heavy)
                          _reveal(
                            startMs: _Timing.name,
                            child: Padding(
                              // Spacing after the last letter pushes the word
                              // left; this equal padding centres it again.
                              padding: const EdgeInsets.only(
                                left: 54 * kWordmarkTracking,
                              ),
                              child: Text(
                                'ARAL',
                                style: wordmarkStyle(
                                  context,
                                  AppTheme.surfaceColor,
                                  size: 54,
                                ).copyWith(
                                  // A soft green halo around the letters.
                                  shadows: [
                                    Shadow(
                                      color: AppTheme.accentColor
                                          .withValues(alpha: 0.35),
                                      blurRadius: 28,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppTheme.spaceMd),

                          // 3 · INVENTORY (light, widely spaced)
                          _reveal(
                            startMs: _Timing.inventory,
                            rise: AppTheme.spaceSm,
                            child: HairlineTitle(
                              text: 'INVENTORY',
                              textColor:
                                  AppTheme.surfaceColor.withValues(alpha: 0.78),
                              lineColor:
                                  AppTheme.accentColor.withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: AppTheme.spaceXl),

                          // 4 · Slogan
                          _reveal(
                            startMs: _Timing.slogan,
                            rise: AppTheme.spaceSm,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Text(
                                'SCAN · STORE · TRACK',
                                style: text.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 4,
                                  color: AppTheme.green300,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                          ),

                          // The scanner zone: from a little above the logo
                          // to a little below the slogan. Positioned(top/
                          // bottom) stretches it over the brand block.
                          if (kScanSweep && _animate)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: -8,
                              bottom: -16,
                              child: IgnorePointer(
                                child: RepaintBoundary(
                                  child: _Scanner(scan: _scan, intro: _intro),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // 5 · Buttons, at the bottom of the screen. Each one fades
                  //     in on its own, slowly.
                  Visibility(
                    visible: hasButtons,
                    // Keep the space even when hidden (signed-in user), so
                    // the brand block does not jump.
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.spaceXl,
                      ),
                      child: Column(
                        children: [
                          _reveal(
                            startMs: _Timing.getStarted,
                            durationMs: _Timing.button,
                            child: SplashPillButton(
                              label: 'Get started',
                              onPressed: widget.onGetStarted,
                              background: AppTheme.accentColor,
                              foreground: AppTheme.textColorPrimary,
                            ),
                          ),
                          const SizedBox(height: AppTheme.spaceMd),
                          _reveal(
                            startMs: _Timing.logIn,
                            durationMs: _Timing.button,
                            child: SplashPillButton(
                              label: 'Log in',
                              onPressed: widget.onLogin,
                              foreground: AppTheme.surfaceColor,
                              // A light border + a faint white fill, so it
                              // clearly reads as a button on the dark page.
                              background:
                                  AppTheme.surfaceColor.withValues(alpha: 0.08),
                              outline:
                                  AppTheme.surfaceColor.withValues(alpha: 0.7),
                              showArrow: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spaceLg),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The big logo with a green glow behind it. NO rings: only the light.
class _GlowingLogo extends StatelessWidget {
  const _GlowingLogo({required this.size, required this.breath});

  final double size;
  final Animation<double> breath;

  @override
  Widget build(BuildContext context) {
    // The glow is about 2.7× the logo, so it scales with it.
    final double glow = size * 2.7;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Opaque green in the middle, clear at the edge. OverflowBox lets
          // it be bigger than the 190 px box without moving anything else.
          OverflowBox(
            maxWidth: glow,
            maxHeight: glow,
            child: AnimatedBuilder(
              animation: breath,
              builder: (context, _) {
                final double b = Curves.easeInOut.transform(breath.value);
                return Transform.scale(
                  scale: 1 + 0.06 * b,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppTheme.accentColor.withValues(alpha: 0.34 + 0.10 * b),
                          AppTheme.accentColor.withValues(alpha: 0.10),
                          AppTheme.accentColor.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
                    ),
                    child: SizedBox(width: glow, height: glow),
                  ),
                );
              },
            ),
          ),
          // White stripes, because the background is dark.
          AralLogo(size: size, stripeColor: AppTheme.surfaceColor),
        ],
      ),
    );
  }
}

/// The scanner: a thin bright-green line with a soft glow that slides slowly
/// down and back up inside its zone (the Positioned area above).
/// Both ends of the line fade out, like the beam of a real barcode scanner.
class _Scanner extends StatelessWidget {
  const _Scanner({required this.scan, required this.intro});

  final Animation<double> scan; // 0 → 1 → 0 ... (one sweep = 3.4 s)
  final Animation<double> intro; // the opening, used only to fade in

  /// Thickness of the bright line, in pixels.
  static const double thickness = 3;

  @override
  Widget build(BuildContext context) {
    // Listenable.merge = "rebuild when EITHER animation changes".
    return AnimatedBuilder(
      animation: Listenable.merge([scan, intro]),
      builder: (context, _) {
        // 0 → 1 between the two moments set in _Timing (after the slogan).
        final double from = _Timing.timeline.at(_Timing.scannerFrom);
        final double to = _Timing.timeline.at(_Timing.scannerTo);
        final double show = ((intro.value - from) / (to - from)).clamp(0.0, 1.0);
        final double pos = Curves.easeInOut.transform(scan.value);

        final Color green = AppTheme.accentColor;
        return Align(
          // Alignment.y goes -1 (top of the zone) … +1 (bottom of the zone).
          alignment: Alignment(0, -1 + 2 * pos),
          child: Container(
            height: thickness,
            decoration: BoxDecoration(
              // clear → green → green → clear, left to right.
              gradient: LinearGradient(
                colors: [
                  green.withValues(alpha: 0.0),
                  green.withValues(alpha: show),
                  green.withValues(alpha: show),
                  green.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 0.18, 0.82, 1.0],
              ),
              // Two soft shadows = the glow: a tight one and a wide faint one.
              boxShadow: [
                BoxShadow(
                  color: green.withValues(alpha: 0.55 * show),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: green.withValues(alpha: 0.16 * show),
                  blurRadius: 36,
                  spreadRadius: 8,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Draws a horizontal line every 20 px; lines near the bottom are brighter.
/// CustomPainter = we draw directly on a canvas, frame by frame (here once).
class _StripesPainter extends CustomPainter {
  const _StripesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    for (double y = 0; y < size.height; y += 20) {
      // y / size.height goes 0 (top) → 1 (bottom): fade in as we go down.
      final double alpha = 0.055 * (y / size.height);
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, 2),
        Paint()..color = AppTheme.surfaceColor.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) => false;
}