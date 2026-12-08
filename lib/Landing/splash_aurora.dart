import 'package:aral_project/Landing/aral_logo.dart';
import 'package:aral_project/Landing/splash_common.dart';
import 'package:aral_project/SharedComponents/staged_reveal.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────────
// SPLASH · "Aurora" (the bright design the team chose)
//
//   ┌──────────────────────────┐
//   │  pale page, green and    │   soft light patches drift slowly
//   │  white lights drifting   │
//   │        [ logo ]          │
//   │         ARAL             │
//   │     ── INVENTORY ──      │
//   │  Every item. Every move. │
//   │        In sight.         │
//   │  one sentence            │
//   │  [   Get started →   ]   │
//   │  Already have an account?│
//   │  Log in                  │
//   └──────────────────────────┘
//
// It replaces the dark "Graphite" splash. The logic (what the buttons do)
// stays in landing_page.dart; this file is only the DESIGN.
// ─────────────────────────────────────────────────────────────────────────────

/// When each part appears, in milliseconds from the start of the opening.
/// (Same idea as the Graphite splash: one controller, parts appear in turn.)
class _Timing {
  static const RevealTimeline timeline = RevealTimeline(2400);

  static const int logo = 0;
  static const int name = 300;
  static const int inventory = 550;
  static const int headline = 900;
  static const int sentence = 1150;
  static const int getStarted = 1450;
  static const int logIn = 1800;

  /// How long ONE part takes to fade in.
  static const int part = 600;
}

class SplashAurora extends StatefulWidget {
  const SplashAurora({
    super.key,
    required this.onGetStarted,
    required this.onLogin,
  });

  /// null = a signed-in user is being sent on automatically: the buttons are
  /// hidden (their space is kept, so nothing jumps).
  final VoidCallback? onGetStarted;
  final VoidCallback? onLogin;

  @override
  State<SplashAurora> createState() => _SplashAuroraState();
}

class _SplashAuroraState extends State<SplashAurora>
    with TickerProviderStateMixin {
  // TickerProviderStateMixin = lets this State own animation controllers
  // (it gives them a "ticker" that fires once per screen frame).

  // The opening: the parts appear one after another.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: _Timing.timeline.duration,
  );

  // The ambient motion: ONE slow breath (12 s) of the drifting lights.
  // repeat(reverse: true) = 0 → 1, then 1 → 0, forever (until dispose).
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: AppTheme.durAmbient,
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return; // run only the first time
    _started = true;

    // The phone's "reduce motion" accessibility setting: show everything at
    // once and keep the lights still.
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1.0;
    } else {
      _intro.forward();
      if (kAmbientMotion) _ambient.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _ambient.dispose();
    super.dispose();
  }

  /// One part of the page: it fades in (and rises a little) at [startMs].
  Widget _reveal({
    required int startMs,
    required Widget child,
    double rise = AppTheme.spaceLg,
  }) {
    return StagedReveal.ms(
      animation: _intro,
      timeline: _Timing.timeline,
      startMs: startMs,
      durationMs: _Timing.part,
      rise: rise,
      child: child,
    );
  }

  /// One soft patch of light: a circle that is coloured in the middle and
  /// clear at the edge. While [_ambient] runs it slides by [shift] pixels.
  ///
  /// Transform.translate moves only the PAINTING (nothing is re-laid-out),
  /// and RepaintBoundary keeps the patch on its own layer, so the drifting
  /// costs almost nothing.
  Widget _patch({
    required double size,
    required Color color,
    required Offset shift,
    double? left,
    double? top,
    double? right,
    double? bottom,
  }) {
    return Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      child: IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _ambient,
            builder: (context, child) {
              final double t = Curves.easeInOut.transform(_ambient.value);
              // `Offset * double` = move that fraction of the way.
              return Transform.translate(offset: shift * t, child: child);
            },
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [color, color.withValues(alpha: 0.0)],
                ),
              ),
              child: SizedBox(width: size, height: size),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool hasButtons = widget.onGetStarted != null;

    final Size screen = MediaQuery.sizeOf(context);
    // The logo shrinks a little on short phones so nothing overflows.
    final double logoSize = (screen.height * 0.19).clamp(96.0, 150.0);
    final double patch = screen.width * 1.05;

    // Dark status-bar icons, because this page is light.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // ── The four drifting lights (bottom layer) ──
            _patch(
              size: patch,
              left: -patch * 0.35,
              top: -patch * 0.25,
              color: AppTheme.accentColor.withValues(alpha: 0.32),
              shift: const Offset(46, 38),
            ),
            _patch(
              size: patch * 0.9,
              right: -patch * 0.45,
              top: screen.height * 0.22,
              color: AppTheme.green300.withValues(alpha: 0.28),
              shift: const Offset(-42, -30),
            ),
            _patch(
              size: patch,
              left: -patch * 0.3,
              bottom: -patch * 0.3,
              color: AppTheme.accentColor.withValues(alpha: 0.24),
              shift: const Offset(52, -34),
            ),
            _patch(
              size: patch * 0.7,
              right: -patch * 0.2,
              bottom: -patch * 0.2,
              color: AppTheme.green100.withValues(alpha: 0.9),
              shift: const Offset(-36, -26),
            ),

            // ── The content ──
            SafeArea(
              child: Column(
                children: [
                  // The brand block is centred in all the space above the
                  // buttons (Expanded + Center).
                  Expanded(
                    // LayoutBuilder gives us the free height. The block is
                    // at least that tall and CENTRED in it; on a very small
                    // screen it scrolls instead of overflowing.
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppTheme.spaceXl,
                              ),
                              child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 1 · Logo (graphite stripes on the light page)
                              _reveal(
                                startMs: _Timing.logo,
                                rise: AppTheme.spaceXl,
                                child: AralLogo(size: logoSize),
                              ),
                              const SizedBox(height: AppTheme.spaceXl),

                              // 2 · ARAL (heavy)
                              _reveal(
                                startMs: _Timing.name,
                                child: Padding(
                                  // Spacing after the last letter pushes the
                                  // word left; this equal padding centres it.
                                  padding: const EdgeInsets.only(
                                    left: 46 * kWordmarkTracking,
                                  ),
                                  child: Text(
                                    'ARAL',
                                    style: wordmarkStyle(
                                      context,
                                      AppTheme.textColorPrimary,
                                      size: 46,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppTheme.spaceMd),

                              // 3 · —— INVENTORY ——
                              _reveal(
                                startMs: _Timing.inventory,
                                rise: AppTheme.spaceSm,
                                child: const HairlineTitle(
                                  text: 'INVENTORY',
                                  textColor: AppTheme.textColorSecondary,
                                  lineColor: AppTheme.textColorSecondary,
                                  letterSpacing: 7,
                                ),
                              ),
                              const SizedBox(height: AppTheme.space2xl),

                              // 4 · Headline: two lines, the last one green
                              _reveal(
                                startMs: _Timing.headline,
                                child: Column(
                                  children: [
                                    Text(
                                      'Every item. Every move.',
                                      textAlign: TextAlign.center,
                                      style: text.headlineMedium?.copyWith(
                                        fontWeight: FontWeight.w900,
                                        height: 1.15,
                                      ),
                                    ),
                                    Text(
                                      'In sight.',
                                      textAlign: TextAlign.center,
                                      style: text.headlineMedium?.copyWith(
                                        fontWeight: FontWeight.w900,
                                        height: 1.15,
                                        color: AppTheme.primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppTheme.spaceMd),

                              // 5 · One sentence
                              _reveal(
                                startMs: _Timing.sentence,
                                rise: AppTheme.spaceSm,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 290,
                                  ),
                                  child: Text(
                                    'Scan a label, confirm the quantity, and '
                                    'your stock is up to date for everyone.',
                                    textAlign: TextAlign.center,
                                    style: text.bodyMedium?.copyWith(
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 6 · Buttons, at the bottom. Hidden (but keeping their
                  //     space) while a signed-in user is sent on.
                  Visibility(
                    visible: hasButtons,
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
                            child: SplashPillButton(
                              label: 'Get started',
                              onPressed: widget.onGetStarted,
                              background: AppTheme.textColorPrimary,
                              foreground: AppTheme.surfaceColor,
                            ),
                          ),
                          const SizedBox(height: AppTheme.spaceSm),
                          _reveal(
                            startMs: _Timing.logIn,
                            rise: AppTheme.spaceSm,
                            child: _LoginLink(onTap: widget.onLogin),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.spaceMd),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Already have an account? Log in": a quiet line instead of a second
/// button (the "Get started" button already leads to the same page).
class _LoginLink extends StatelessWidget {
  const _LoginLink({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextStyle? base = Theme.of(context).textTheme.bodyMedium;

    return Semantics(
      button: true,
      label: 'Log in',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppTheme.borderRadiusSm,
        child: Padding(
          // Vertical padding makes the touch area taller than the text.
          padding: const EdgeInsets.symmetric(
            vertical: AppTheme.spaceMd,
            horizontal: AppTheme.spaceMd,
          ),
          child: Text.rich(
            TextSpan(
              style: base,
              children: [
                const TextSpan(text: 'Already have an account? '),
                TextSpan(
                  text: 'Log in',
                  style: base?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textColorPrimary,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}