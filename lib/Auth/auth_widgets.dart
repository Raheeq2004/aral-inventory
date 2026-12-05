import 'dart:math' as math;

import 'package:aral_project/Theme/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Shared tokens
// ─────────────────────────────────────────────────────────────────────────────

abstract final class AuthColors {
  static const navy = Color(0xFF162B49);
  static const orange = Color(0xFFD96B27);
  static const pageBackground = Color(0xFFF4F6FA);
}

enum AuthMode { login, signUp }

// ─────────────────────────────────────────────────────────────────────────────
// Layout
// ─────────────────────────────────────────────────────────────────────────────

abstract final class AuthLayout {
  /// Content (and the wave) is capped to this width on wide screens; the navy
  /// header background still spans the full width.
  static const double maxWidth = 480;
}

// ─────────────────────────────────────────────────────────────────────────────
// Header with curved Log in / Sign up switcher
// ─────────────────────────────────────────────────────────────────────────────

class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.mode,
    required this.progress,
    required this.onModeSelected,
  });

  /// Current mode (drives the title text).
  final AuthMode mode;

  /// 0 = login, 1 = sign up. Drives the wave, ripple and tab colors.
  final Animation<double> progress;
  final ValueChanged<AuthMode> onModeSelected;

  static const double _tabsHeight = 56;

  @override
  Widget build(BuildContext context) {
    final isLogin = mode == AuthMode.login;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: AuthColors.navy,
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AuthLayout.maxWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
                  child: Row(
                    children: [
                      const _LogoTile(),
                      const SizedBox(width: 14),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              ...previous,
                              if (current != null) current,
                            ],
                          ),
                          child: Column(
                            key: ValueKey(mode),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'ARAL INVENTORY',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.4,
                                  color: AuthColors.orange,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isLogin
                                    ? 'Welcome back'
                                    : 'Create your account',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                isLogin
                                    ? 'Sign in to continue managing your inventory.'
                                    : 'Join ARAL and start managing your inventory.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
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
        SizedBox(
          height: _tabsHeight,
          child: AnimatedBuilder(
            animation: progress,
            builder: (context, _) {
              final p = progress.value;
              return Stack(
                children: [
                  Positioned.fill(child: CustomPaint(painter: _WavePainter(p))),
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
                              color: Color.lerp(
                                AuthColors.navy,
                                Colors.white,
                                p,
                              )!,
                              onTap: () => onModeSelected(AuthMode.login),
                            ),
                          ),
                          Expanded(
                            child: _TabLabel(
                              label: 'Sign up',
                              color: Color.lerp(
                                Colors.white,
                                AuthColors.navy,
                                p,
                              )!,
                              onTap: () => onModeSelected(AuthMode.signUp),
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
      ],
    );
  }
}

class _LogoTile extends StatelessWidget {
  const _LogoTile();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: AppTheme.sunriseGradient,
      ),
      child: const Icon(Icons.crop_free, color: Colors.white, size: 24),
    );
  }
}

class _TabLabel extends StatelessWidget {
  const _TabLabel({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Align(
          alignment: const Alignment(0, -0.2),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the NAVY area above a wavy edge (the page body below stays plain
/// white, so there is no white-over-navy seam). The crest slides from under
/// "Log in" (p = 0) to under "Sign up" (p = 1) while a ripple travels across
/// the edge, fading out at both ends. Redraws only when [p] changes.
class _WavePainter extends CustomPainter {
  const _WavePainter(this.p);

  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final contentW = math.min(w, AuthLayout.maxWidth);
    final left = (w - contentW) / 2;

    final baseY = h * 0.80;
    final crestY = h * 0.10;
    final crestX = left + contentW * (0.25 + 0.5 * p);
    final reach = contentW * 0.36;
    final rippleAmp = 4.5 * math.sin(math.pi * p); // 0 at both ends

    // Start above the box (overdraw) so it merges with the header block.
    final path = Path()
      ..moveTo(0, -2)
      ..lineTo(w, -2);

    const steps = 72;
    for (var i = steps; i >= 0; i--) {
      final x = w * i / steps;
      final u = ((x - crestX) / reach).clamp(-1.0, 1.0);
      final bump = 0.5 + 0.5 * math.cos(math.pi * u);
      final ripple =
          rippleAmp * math.sin(2 * math.pi * (x / contentW - p) * 1.4);
      final y = baseY - (baseY - crestY) * bump + ripple;
      path.lineTo(x, y);
    }
    path.close();

    canvas.drawPath(path, Paint()..color = AuthColors.navy);
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.p != p;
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

class AuthSectionLabel extends StatelessWidget {
  const AuthSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
        color: AuthColors.orange,
      ),
    );
  }
}

class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    required this.icon,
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
  final IconData icon;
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

  OutlineInputBorder _border(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    final idleColor = widget.hasError ? Colors.red : AppTheme.borderColor;
    final focusColor = widget.hasError ? Colors.red : AuthColors.navy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textColorPrimary,
                ),
              ),
            ),
            if (widget.labelTrailing != null) widget.labelTrailing!,
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: widget.controller,
          obscureText: _obscure,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          onFieldSubmitted: widget.onSubmitted,
          validator: widget.validator,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 13,
              horizontal: 12,
            ),
            hintText: widget.hint,
            hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade400),
            errorStyle: const TextStyle(fontSize: 11),
            prefixIcon: Icon(widget.icon, size: 18),
            suffixIcon: widget.isPassword
                ? IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                  )
                : null,
            enabledBorder: _border(idleColor),
            border: _border(idleColor),
            focusedBorder: _border(focusColor, 1.5),
            errorBorder: _border(Colors.red),
            focusedErrorBorder: _border(Colors.red, 1.5),
          ),
        ),
      ],
    );
  }
}

/// 4-segment strength bar. Listens to [controller] itself, so only this bar
/// rebuilds while typing (not the whole page).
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
        final barColor = strength <= 1
            ? Colors.red
            : strength == 2
            ? Colors.orange
            : Colors.green;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: List.generate(4, (i) {
                return Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 4,
                    margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                    decoration: BoxDecoration(
                      color: i < strength ? barColor : const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 4),
            const Text(
              'At least 8 characters, with a number',
              style: TextStyle(
                fontSize: 11,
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
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: data == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 16),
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
    final (bg, border, fg, accent, icon) = switch (data.kind) {
      AuthBannerKind.error => (
        const Color(0xFFFDF2F2),
        Colors.red.shade300,
        const Color(0xFF991B1B),
        Colors.red,
        Icons.error_outline,
      ),
      AuthBannerKind.success => (
        const Color(0xFFF0FDF4),
        Colors.green.shade300,
        const Color(0xFF166534),
        Colors.green,
        Icons.mark_email_read_outlined,
      ),
      AuthBannerKind.warning => (
        const Color(0xFFFFFBEB),
        const Color(0xFFF59E0B),
        const Color(0xFF92400E),
        const Color(0xFFD97706),
        Icons.hourglass_empty,
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (data.title != null) ...[
                  Text(
                    data.title!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(data.message, style: TextStyle(fontSize: 12, color: fg)),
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
      height: 48,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AuthColors.navy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AuthColors.navy.withValues(alpha: 0.75),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      label,
                      key: ValueKey(label),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (showArrow) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward, size: 16),
                  ],
                ],
              ),
      ),
    );
  }
}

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
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.textColorPrimary,
          side: BorderSide(color: AppTheme.borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AuthColors.navy,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _GoogleBadge(),
                  const SizedBox(width: 10),
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        label,
                        key: ValueKey(label),
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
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

class _GoogleBadge extends StatelessWidget {
  const _GoogleBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: Color(0xFF4285F4),
        ),
      ),
    );
  }
}

class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, this.label = 'OR'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Divider(color: AppTheme.borderColor)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: AppTheme.textColorSecondary,
            ),
          ),
        ),
        Expanded(child: Divider(color: AppTheme.borderColor)),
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
    return Center(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: Row(
          key: ValueKey(action),
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '$prompt ',
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textColorSecondary,
                ),
              ),
            ),
            GestureDetector(
              onTap: onTap,
              child: Text(
                action,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.orange,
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
    return GestureDetector(
      onTap: onTap,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AuthColors.orange,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// "Request sent" view (shown after sign-up)
// ─────────────────────────────────────────────────────────────────────────────

class AuthRequestSentView extends StatelessWidget {
  const AuthRequestSentView({
    super.key,
    required this.email,
    required this.onGoToLogin,
  });

  final String email;
  final VoidCallback onGoToLogin;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      gradient: AppTheme.sunriseGradient,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.crop_free,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Request sent',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textColorPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your admin needs to approve $email before you can start scanning.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.textColorSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: const Column(
                    children: [
                      _StatusRow(
                        icon: Icons.check_circle,
                        color: Colors.green,
                        text: 'Account created',
                      ),
                      SizedBox(height: 12),
                      _StatusRow(
                        icon: Icons.schedule,
                        color: AuthColors.orange,
                        text: 'Waiting for admin approval',
                      ),
                      SizedBox(height: 12),
                      _StatusRow(
                        icon: Icons.qr_code_scanner,
                        color: Colors.grey,
                        text: 'Start scanning',
                        muted: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AuthPrimaryButton(
                  label: 'Go to log in',
                  onPressed: onGoToLogin,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.color,
    required this.text,
    this.muted = false,
  });

  final IconData icon;
  final Color color;
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 10),
        Text(text, style: TextStyle(color: muted ? Colors.grey : null)),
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
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AuthColors.orange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.lock_reset,
              color: AuthColors.orange,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Reset password',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AuthColors.navy,
              ),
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
            const Text(
              "Enter your account email and we'll send you a link to reset your password.",
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textColorSecondary,
              ),
            ),
            const SizedBox(height: 14),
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
              decoration: InputDecoration(
                hintText: 'email@gmail.com',
                prefixIcon: const Icon(Icons.email_outlined, size: 18),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(fontSize: 12, color: Colors.red),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      actions: [
        TextButton(
          onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppTheme.textColorSecondary),
          ),
        ),
        ElevatedButton(
          onPressed: _isSending ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AuthColors.navy,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: _isSending
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Send reset link'),
        ),
      ],
    );
  }
}
