import 'dart:math' as math;

import 'package:aral_project/Landing/aral_logo.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

import 'auth_common.dart';

// The bright header: logo, title, Log in | Sign up tabs, the wave.
// (Split out of auth_widgets.dart, fix 4.6.)

// ─────────────────────────────────────────────────────────────────────────────
// Header: ONE bright mint surface with the logo, the title and a wavy edge
// ─────────────────────────────────────────────────────────────────────────────

/// The top of the page. It is a single surface:
///   • a BRIGHT gradient (white at the top → pale mint at the bottom, the
///     "Aurora" look), with a soft green glow behind the logo,
///   • the logo, "ARAL INVENTORY", a title and a sentence (all DARK text),
///   • a wavy bottom edge. The page colour is "cut" into the header by
///     that wave, so the gradient flows behind the tabs without any seam.
///
/// If [progress] is given, the "Log in" and "Sign up" tabs sit on the wave and
/// the wave's crest slides under the chosen tab (0 = Log in, 1 = Sign up).
/// If [progress] is null there are no tabs: a calm, still wave (used on the
/// "Request sent" screen).
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.intro,
    this.progress,
    this.onModeSelected,
  });

  final String title;
  final String subtitle;

  /// The opening animation (see AuthTiming).
  final Animation<double> intro;

  /// 0 = Log in, 1 = Sign up. Null = no tabs.
  final Animation<double>? progress;
  final ValueChanged<AuthMode>? onModeSelected;

  static const double _logoSize = 52;
  static const double _tabsHeight = 56;
  static const double _plainWaveHeight = 36;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Animation<double> p = progress ?? const AlwaysStoppedAnimation(0.5);
    final double waveHeight = progress == null ? _plainWaveHeight : _tabsHeight;

    return ClipRect(
      // ClipRect: the glows are bigger than the header; cut them at its edge.
      child: Stack(
        children: [
          // ── Layer 1: the dark gradient and the two green glows ──
          Positioned.fill(child: _HeaderBackground(progress: p)),

          // ── Layer 2: logo + words, then the wave (and tabs) ──
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // SafeArea keeps the words below the phone's status bar, while
              // the header colour above still reaches the top of the screen.
              SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AuthLayout.maxWidth,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppTheme.spaceXl,
                        AppTheme.spaceXl,
                        AppTheme.spaceXl,
                        AppTheme.spaceXs,
                      ),
                      child: Row(
                        children: [
                          AuthReveal(
                            intro: intro,
                            startMs: AuthTiming.logo,
                            rise: AppTheme.spaceLg,
                            // The default stripe colour is graphite: right for
                            // a bright background.
                            child: const AralLogo(size: _logoSize),
                          ),
                          const SizedBox(width: AppTheme.spaceLg),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AuthReveal(
                                  intro: intro,
                                  startMs: AuthTiming.name,
                                  child: Text(
                                    'ARAL INVENTORY',
                                    style: text.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 2,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppTheme.spaceXs),
                                AuthReveal(
                                  intro: intro,
                                  startMs: AuthTiming.title,
                                  // When the title changes, the old words
                                  // fade out while the new ones fade in.
                                  child: AnimatedSwitcher(
                                    duration: AppTheme.durMedium,
                                    // While two titles overlap (old fading
                                    // out, new fading in), keep both on the
                                    // left edge instead of the centre.
                                    layoutBuilder: (current, previous) => Stack(
                                      alignment: Alignment.centerLeft,
                                      children: [...previous, ?current],
                                    ),
                                    child: Column(
                                      key: ValueKey(title),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: text.titleLarge?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(subtitle, style: text.bodySmall),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── The wave, with the tabs on top of it ──
              AuthReveal(
                intro: intro,
                startMs: AuthTiming.switcher,
                rise: 0,
                child: SizedBox(
                  height: waveHeight,
                  child: AnimatedBuilder(
                    animation: p,
                    builder: (context, _) {
                      final double v = p.value;
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _WavePainter(v)),
                          ),
                          if (progress != null)
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: AuthLayout.maxWidth,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _TabLabel(
                                        label: 'Log in',
                                        selected: v < 0.5,
                                        // dark on the crest → grey when
                                        // the crest moves away
                                        color: Color.lerp(
                                          AppTheme.textColorPrimary,
                                          AppTheme.textColorSecondary,
                                          v,
                                        )!,
                                        onTap: () => onModeSelected?.call(
                                          AuthMode.login,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: _TabLabel(
                                        label: 'Sign up',
                                        selected: v >= 0.5,
                                        color: Color.lerp(
                                          AppTheme.textColorSecondary,
                                          AppTheme.textColorPrimary,
                                          v,
                                        )!,
                                        onTap: () => onModeSelected?.call(
                                          AuthMode.signUp,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The header's background: white → pale mint, a big soft green glow behind
/// the logo (top-left) and a smaller one under the tab that is NOT selected.
/// The small glow slides across when the tab changes, together with the wave.
class _HeaderBackground extends StatelessWidget {
  const _HeaderBackground({required this.progress});

  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      // The gradient lives in the theme (auroraHeaderGradient).
      decoration: const BoxDecoration(gradient: AppTheme.auroraHeaderGradient),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Glow 1: behind the logo.
          const Positioned(
            left: -70,
            top: -40,
            child: _Glow(size: 280, alpha: 0.30),
          ),
          // Glow 2: centred on the bottom edge, following the wave.
          // LayoutBuilder tells us the width, so we can place it by hand.
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) {
                return AnimatedBuilder(
                  animation: progress,
                  builder: (context, _) {
                    // t: 0 = left edge … 1 = right edge. It starts on the
                    // right (under "Sign up") while "Log in" is selected and
                    // moves to the left when "Sign up" is chosen.
                    final double t = 0.88 - 0.70 * progress.value;
                    const double size = 190;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: box.maxWidth * t - size / 2,
                          bottom: -size / 2,
                          child: const _Glow(size: size, alpha: 0.26),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A soft green circle: opaque green in the middle, clear at the edge.
class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              AppTheme.accentColor.withValues(alpha: alpha),
              AppTheme.accentColor.withValues(alpha: 0.0),
            ],
          ),
        ),
        child: SizedBox(width: size, height: size),
      ),
    );
  }
}

class _TabLabel extends StatelessWidget {
  const _TabLabel({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Align(
          alignment: const Alignment(0, 0.2),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(fontWeight: FontWeight.w600, color: color),
          ),
        ),
      ),
    );
  }
}

/// Paints the wavy edge. What it draws is the page colour below the wave (the
/// bright gradient behind it shows through everywhere else), plus a thin green
/// line with a soft glow along the edge.
///   p = 0 → the crest is under "Log in", p = 1 → under "Sign up",
///   and a small ripple travels along the edge while it moves.
/// CustomPainter = we draw on a canvas ourselves. It redraws only when `p`
/// changes (shouldRepaint).
class _WavePainter extends CustomPainter {
  const _WavePainter(this.p);

  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    // The content is capped to AuthLayout.maxWidth on wide screens, so the
    // crest positions are measured inside that centred column.
    final double contentW = w < AuthLayout.maxWidth ? w : AuthLayout.maxWidth;
    final double left = (w - contentW) / 2;

    final double baseY = h * 0.80; // the edge, away from the crest
    final double crestY = h * 0.10; // the edge, at the crest
    final double crestX = left + contentW * (0.25 + 0.5 * p);
    final double reach = contentW * 0.36; // how wide the crest is
    final double rippleAmp = 4.5 * math.sin(math.pi * p); // 0 at both ends

    // The edge as a list of points, left to right.
    final Path edge = Path();
    const int steps = 72;
    for (int i = 0; i <= steps; i++) {
      final double x = w * i / steps;
      // u: -1 … 1 across the crest, 0 exactly at its centre.
      final double u = ((x - crestX) / reach).clamp(-1.0, 1.0);
      final double bump = 0.5 + 0.5 * math.cos(math.pi * u);
      final double ripple =
          rippleAmp * math.sin(2 * math.pi * (x / contentW - p) * 1.4);
      final double y = baseY - (baseY - crestY) * bump + ripple;
      if (i == 0) {
        edge.moveTo(x, y);
      } else {
        edge.lineTo(x, y);
      }
    }

    // 1) The light page: the edge, then down and back along the bottom.
    final Path page = Path.from(edge)
      ..lineTo(w, h + 2)
      ..lineTo(0, h + 2)
      ..close();
    canvas.drawPath(page, Paint()..color = AppTheme.backgroundColor);

    // 2) A wide faint stroke (the glow) and a thin bright one (the line).
    final Paint glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7
      ..color = AppTheme.accentColor.withValues(alpha: 0.16);
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6
      ..color = AppTheme.accentColor;
    canvas.drawPath(edge, glow);
    canvas.drawPath(edge, line);
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.p != p;
}
