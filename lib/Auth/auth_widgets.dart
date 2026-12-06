import 'dart:math' as math;

import 'package:aral_project/Landing/aral_logo.dart';
import 'package:aral_project/SharedComponents/staged_reveal.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// THE PIECES OF THE LOG IN / SIGN UP PAGES  ·  design "A"
//
//   ┌──────────────────────────┐
//   │  dark green header       │  logo, ARAL INVENTORY, title, sentence
//   │   ╭──╮  Log in | Sign up │  a wave; the crest slides under the tab
//   │──╯  ╰───────────────────│
//   │  light page              │  fields, buttons, Google, footer link
//   └──────────────────────────┘
//
// Colours, radii and sizes all come from AppTheme. The logic (what happens
// when you press a button) stays in auth_page.dart.
// ─────────────────────────────────────────────────────────────────────────────

enum AuthMode { login, signUp }

abstract final class AuthLayout {
  /// On wide screens the content is capped to this width; the dark header
  /// background still spans the full width.
  static const double maxWidth = 480;
}

/// When each part of the page appears, in milliseconds from the start of the
/// opening (same idea and same rhythm as the splash screen).
abstract final class AuthTiming {
  static const RevealTimeline timeline = RevealTimeline(1700);

  static const int logo = 0;
  static const int name = 150;
  static const int title = 300;
  static const int switcher = 500;
  static const int fields = 650;
  static const int actions = 850;

  /// How long ONE part takes to fade in.
  static const int part = 600;
}

/// Fades a part of the page in, at one of the moments in [AuthTiming].
/// `intro` is the controller that counts 0 → 1 over AuthTiming.timeline.
class AuthReveal extends StatelessWidget {
  const AuthReveal({
    super.key,
    required this.intro,
    required this.startMs,
    required this.child,
    this.rise = AppTheme.spaceMd,
  });

  final Animation<double> intro;
  final int startMs;
  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return StagedReveal.ms(
      animation: intro,
      timeline: AuthTiming.timeline,
      startMs: startMs,
      durationMs: AuthTiming.part,
      rise: rise,
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Header: ONE dark green surface with the logo, the title and a wavy edge
// ─────────────────────────────────────────────────────────────────────────────

/// The top of the page. It is a single surface:
///   • a dark gradient (graphite at the top → deep green at the bottom),
///     with a green glow behind the logo,
///   • the logo, "ARAL INVENTORY", a title and a sentence,
///   • a wavy bottom edge. The light page is "cut" into the dark surface by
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
              // the dark colour above still reaches the top of the screen.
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
                            child: const AralLogo(
                              size: _logoSize,
                              stripeColor: AppTheme.surfaceColor,
                            ),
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
                                      color: AppTheme.green300,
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
                                      children: [
                                        ...previous,
                                        if (current != null) current,
                                      ],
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
                                            color: AppTheme.surfaceColor,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          subtitle,
                                          style: text.bodySmall?.copyWith(
                                            color: AppTheme.surfaceColor
                                                .withValues(alpha: 0.72),
                                          ),
                                        ),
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
                                        // dark on the light crest → white
                                        // when the crest moves away
                                        color: Color.lerp(
                                          AppTheme.graphite900,
                                          AppTheme.surfaceColor,
                                          v,
                                        )!,
                                        onTap: () =>
                                            onModeSelected?.call(AuthMode.login),
                                      ),
                                    ),
                                    Expanded(
                                      child: _TabLabel(
                                        label: 'Sign up',
                                        selected: v >= 0.5,
                                        color: Color.lerp(
                                          AppTheme.surfaceColor,
                                          AppTheme.graphite900,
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

/// The header's background: graphite → deep green, a big green glow behind
/// the logo (top-left) and a smaller one under the tab that is NOT selected.
/// The small glow slides across when the tab changes, together with the wave.
class _HeaderBackground extends StatelessWidget {
  const _HeaderBackground({required this.progress});

  final Animation<double> progress;

  /// The deep green at the bottom of the gradient (graphite + a bit of green).
  static const Color _deepGreen = Color(0xFF0F2A22);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.graphite900, _deepGreen],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Glow 1: behind the logo.
          Positioned(
            left: -70,
            top: -40,
            child: const _Glow(size: 280, alpha: 0.38),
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
                          child: const _Glow(size: size, alpha: 0.30),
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
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the wavy edge. What it draws is the LIGHT page below the wave (the
/// dark gradient behind it shows through everywhere else), plus a thin green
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

/// The light area under the header that holds the form (and the buttons).
/// It only adds padding and the maximum width; the colour comes from the
/// page background, which the wave above already matches.
class AuthBody extends StatelessWidget {
  const AuthBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AuthLayout.maxWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.spaceXl,
              AppTheme.spaceSm,
              AppTheme.spaceXl,
              AppTheme.spaceXl,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Show / hide wrapper driven by an animation
// ─────────────────────────────────────────────────────────────────────────────

/// Grows/fades [child] in as [animation] goes 0 → 1 and removes it from the
/// tree entirely at 0 (so hidden fields can't take focus or be validated).
class AuthCollapsible extends StatelessWidget {
  const AuthCollapsible({
    super.key,
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        if (t == 0) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: t,
            child: Opacity(opacity: t, child: child),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Form pieces
// ─────────────────────────────────────────────────────────────────────────────

class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    this.isPassword = false,
    this.hasError = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.validator,
    this.labelTrailing,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final bool isPassword;

  /// Forces the red border (e.g. wrong credentials) without showing text.
  final bool hasError;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;

  /// Shown on the right of the label row (e.g. "Forgot password?").
  final Widget? labelTrailing;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  late bool _obscure = widget.isPassword;

  /// The theme's field border, with the rounder "md" corners of this page and
  /// a slightly darker idle line so the field stands out on the grey sheet.
  OutlineInputBorder _border(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: AppTheme.borderRadiusMd,
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Color idle = widget.hasError
        ? AppTheme.errorColor
        : AppTheme.graphite300;
    final Color focus = widget.hasError
        ? AppTheme.errorColor
        : AppTheme.primaryColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.label,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.graphite700,
                ),
              ),
            ),
            if (widget.labelTrailing != null) widget.labelTrailing!,
          ],
        ),
        const SizedBox(height: AppTheme.spaceSm - 2),
        TextFormField(
          controller: widget.controller,
          obscureText: _obscure,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          onFieldSubmitted: widget.onSubmitted,
          validator: widget.validator,
          style: text.bodyMedium?.copyWith(color: AppTheme.textColorPrimary),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: text.bodyMedium?.copyWith(
              color: AppTheme.textColorSecondary.withValues(alpha: 0.75),
            ),
            errorStyle: text.bodySmall?.copyWith(color: AppTheme.errorColor),
            suffixIcon: widget.isPassword
                ? IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: AppTheme.iconMd,
                      color: AppTheme.textColorSecondary,
                    ),
                  )
                : null,
            enabledBorder: _border(idle, AppTheme.borderThin),
            border: _border(idle, AppTheme.borderThin),
            focusedBorder: _border(focus, AppTheme.borderThick),
            errorBorder: _border(AppTheme.errorColor, AppTheme.borderMedium),
            focusedErrorBorder: _border(
              AppTheme.errorColor,
              AppTheme.borderThick,
            ),
          ),
        ),
      ],
    );
  }
}

/// 4-segment strength bar. Listens to [controller] itself, so only this bar
/// rebuilds while typing (not the whole page).
///   weak / fair   → yellow (needs attention)
///   good / strong → forest green
class AuthPasswordStrength extends StatelessWidget {
  const AuthPasswordStrength({super.key, required this.controller});

  final TextEditingController controller;

  static int score(String password) {
    if (password.isEmpty) return 0;
    var s = 0;
    if (password.length >= 8) s++;
    if (RegExp(r'\d').hasMatch(password)) s++;
    if (RegExp(r'[A-Z]').hasMatch(password)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) s++;
    return s.clamp(1, 4);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final strength = score(value.text);
        final barColor = strength <= 2
            ? AppTheme.warningBorder
            : AppTheme.successColor;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: List.generate(4, (i) {
                return Expanded(
                  child: AnimatedContainer(
                    duration: AppTheme.durBase,
                    height: 4,
                    margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                    decoration: BoxDecoration(
                      color: i < strength ? barColor : AppTheme.graphite100,
                      borderRadius: AppTheme.borderRadiusFull,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: AppTheme.spaceXs),
            Text(
              'At least 8 characters, with a number',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.textColorSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Banners
//   error   → white, red border + icon, dark text (never a red fill)
//   warning → yellow
//   success → white, forest-green border + icon
// ─────────────────────────────────────────────────────────────────────────────

enum AuthBannerKind { error, warning, success }

class AuthBannerData {
  const AuthBannerData({required this.kind, required this.message, this.title});

  final AuthBannerKind kind;
  final String? title;
  final String message;
}

/// Animates a banner in/out above the form.
class AuthBannerSlot extends StatelessWidget {
  const AuthBannerSlot({super.key, required this.data});

  final AuthBannerData? data;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: AppTheme.durBase,
      curve: AppTheme.easeEnter,
      alignment: Alignment.topCenter,
      child: data == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: AppTheme.spaceLg),
              child: _AuthBanner(data: data!),
            ),
    );
  }
}

class _AuthBanner extends StatelessWidget {
  const _AuthBanner({required this.data});

  final AuthBannerData data;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // (fill, border, text colour, icon colour, icon)
    final (fill, border, fg, iconColor, icon) = switch (data.kind) {
      AuthBannerKind.error => (
        AppTheme.surfaceColor,
        AppTheme.errorColor,
        AppTheme.textColorPrimary,
        AppTheme.errorColor,
        Icons.error_outline_rounded,
      ),
      AuthBannerKind.success => (
        AppTheme.surfaceColor,
        AppTheme.successColor,
        AppTheme.textColorPrimary,
        AppTheme.successColor,
        Icons.mark_email_read_outlined,
      ),
      AuthBannerKind.warning => (
        AppTheme.warningContainer,
        AppTheme.warningBorder,
        AppTheme.warningColor,
        AppTheme.warningColor,
        Icons.hourglass_empty_rounded,
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(color: border, width: AppTheme.borderMedium),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: AppTheme.iconMd),
          const SizedBox(width: AppTheme.spaceMd - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (data.title != null) ...[
                  Text(
                    data.title!,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(data.message, style: text.bodySmall?.copyWith(color: fg)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Buttons and small bits
// ─────────────────────────────────────────────────────────────────────────────

/// A small dark spinner for buttons that are busy.
class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: AppTheme.iconMd,
      height: AppTheme.iconMd,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: AppTheme.textColorPrimary,
      ),
    );
  }
}

/// The main button: bright logo green with dark text, pill-shaped.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.showArrow = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppTheme.controlHeight + AppTheme.spaceXs,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.accentColor,
          foregroundColor: AppTheme.textColorPrimary,
          // While loading, keep the green (a bit softer) instead of grey.
          disabledBackgroundColor: AppTheme.accentColor.withValues(alpha: 0.7),
          disabledForegroundColor: AppTheme.textColorPrimary,
          elevation: 0,
          shape: const StadiumBorder(),
        ),
        child: loading
            ? const _ButtonSpinner()
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: AppTheme.durBase,
                    child: Text(label, key: ValueKey(label)),
                  ),
                  if (showArrow) ...[
                    const SizedBox(width: AppTheme.spaceSm),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: AppTheme.iconMd,
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// "Continue with Google": white pill with a dark outline.
class AuthGoogleButton extends StatelessWidget {
  const AuthGoogleButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppTheme.controlHeight + AppTheme.spaceXs,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppTheme.surfaceColor,
          foregroundColor: AppTheme.textColorPrimary,
          side: const BorderSide(
            color: AppTheme.textColorPrimary,
            width: AppTheme.borderMedium,
          ),
          shape: const StadiumBorder(),
        ),
        child: loading
            ? const _ButtonSpinner()
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // The "G" keeps Google's own blue: it is their mark.
                  Text(
                    'G',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF4285F4),
                    ),
                  ),
                  const SizedBox(width: AppTheme.spaceSm + 2),
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: AppTheme.durBase,
                      child: Text(
                        label,
                        key: ValueKey(label),
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, this.label = 'or'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMd),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.textColorSecondary,
            ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// "New here? Create account" / "Already have an account? Log in".
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.prompt,
    required this.action,
    required this.onTap,
  });

  final String prompt;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextStyle? base = Theme.of(context).textTheme.bodyMedium;

    return Center(
      child: AnimatedSwitcher(
        duration: AppTheme.durBase,
        child: Row(
          key: ValueKey(action),
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '$prompt ',
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: base?.copyWith(color: AppTheme.textColorSecondary),
              ),
            ),
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                // Vertical padding makes the touch area taller than the text.
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppTheme.spaceSm,
                  ),
                  child: Text(
                    action,
                    style: base?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AuthTextLink extends StatelessWidget {
  const AuthTextLink({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppTheme.primaryColor,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// "Request sent" view (shown after sign-up)
// Same look as the form page: dark header on top, light sheet below.
// ─────────────────────────────────────────────────────────────────────────────

class AuthRequestSentView extends StatefulWidget {
  const AuthRequestSentView({
    super.key,
    required this.email,
    required this.onGoToLogin,
  });

  final String email;
  final VoidCallback onGoToLogin;

  @override
  State<AuthRequestSentView> createState() => _AuthRequestSentViewState();
}

class _AuthRequestSentViewState extends State<AuthRequestSentView>
    with SingleTickerProviderStateMixin {
  // Its own opening: the header parts, then the card, then the button.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: AuthTiming.timeline.duration,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1.0;
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return CustomScrollView(
      physics: const ClampingScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeader(
                title: 'Request sent',
                subtitle: 'Waiting for your admin.',
                intro: _intro,
              ),
              Expanded(
                child: AuthBody(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AuthReveal(
                        intro: _intro,
                        startMs: AuthTiming.switcher,
                        child: Text(
                          'Your admin needs to approve ${widget.email} before you can start scanning.',
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(
                            color: AppTheme.textColorSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXl),
                      AuthReveal(
                        intro: _intro,
                        startMs: AuthTiming.fields,
                        child: Container(
                          padding: const EdgeInsets.all(AppTheme.spaceLg),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceColor,
                            borderRadius: AppTheme.borderRadiusMd,
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: const Column(
                            children: [
                              _StatusRow(
                                icon: Icons.check_circle_rounded,
                                color: AppTheme.successColor,
                                text: 'Account created',
                              ),
                              SizedBox(height: AppTheme.spaceMd),
                              _StatusRow(
                                icon: Icons.schedule_rounded,
                                color: AppTheme.warningColor,
                                text: 'Waiting for admin approval',
                                bold: true,
                              ),
                              SizedBox(height: AppTheme.spaceMd),
                              _StatusRow(
                                icon: Icons.qr_code_scanner_rounded,
                                color: AppTheme.textColorSecondary,
                                text: 'Start scanning',
                                muted: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXl),
                      AuthReveal(
                        intro: _intro,
                        startMs: AuthTiming.actions,
                        child: AuthPrimaryButton(
                          label: 'Go to log in',
                          onPressed: widget.onGoToLogin,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.color,
    required this.text,
    this.muted = false,
    this.bold = false,
  });

  final IconData icon;
  final Color color;
  final String text;
  final bool muted;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: AppTheme.iconMd),
        const SizedBox(width: AppTheme.spaceMd - 2),
        Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: bold ? FontWeight.w700 : null,
            color: muted
                ? AppTheme.textColorSecondary
                : AppTheme.textColorPrimary,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Forgot password dialog
// ─────────────────────────────────────────────────────────────────────────────

/// Returns the email the reset link was sent to, or null if cancelled.
Future<String?> showForgotPasswordDialog(
  BuildContext context, {
  required String initialEmail,
  required Future<void> Function(String email) onSend,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) =>
        _ForgotPasswordDialog(initialEmail: initialEmail, onSend: onSend),
  );
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({
    required this.initialEmail,
    required this.onSend,
  });

  final String initialEmail;
  final Future<void> Function(String email) onSend;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialEmail,
  );
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _isSending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSending || !_formKey.currentState!.validate()) return;

    setState(() {
      _isSending = true;
      _error = null;
    });

    final email = _controller.text.trim().toLowerCase();
    try {
      await widget.onSend(email);
      if (mounted) Navigator.of(context).pop(email);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = e.code == 'invalid-email'
            ? 'Please enter a valid email address.'
            : (e.message ?? 'Could not send reset link.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return AlertDialog(
      title: Row(
        children: [
          // Mint tile with the lock icon.
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppTheme.primaryContainer,
              borderRadius: AppTheme.borderRadiusSm,
            ),
            child: const Icon(
              Icons.lock_reset_rounded,
              color: AppTheme.onPrimaryContainer,
              size: AppTheme.iconMd,
            ),
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(
            child: Text(
              'Reset password',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "Enter your account email and we'll send you a link to reset your password.",
              style: text.bodyMedium?.copyWith(
                color: AppTheme.textColorSecondary,
              ),
            ),
            const SizedBox(height: AppTheme.spaceLg),
            TextFormField(
              controller: _controller,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                final email = (v ?? '').trim();
                if (email.isEmpty) return 'Enter your email';
                if (!email.contains('@') || !email.contains('.')) {
                  return 'Enter a valid email address';
                }
                return null;
              },
              decoration: const InputDecoration(
                hintText: 'email@gmail.com',
                prefixIcon: Icon(Icons.email_outlined, size: AppTheme.iconMd),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppTheme.spaceMd),
              _AuthBanner(
                data: AuthBannerData(
                  kind: AuthBannerKind.error,
                  message: _error!,
                ),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppTheme.spaceXl,
        0,
        AppTheme.spaceXl,
        AppTheme.spaceLg,
      ),
      actions: [
        TextButton(
          onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSending ? null : _submit,
          child: _isSending ? const _ButtonSpinner() : const Text('Send reset link'),
        ),
      ],
    );
  }
}