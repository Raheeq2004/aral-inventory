import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

import 'auth_common.dart';

// The page body and the form fields (with the password-strength bar).
// (Split out of auth_widgets.dart, fix 4.6.)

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
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppTheme.textColorSecondary),
            ),
          ],
        );
      },
    );
  }
}
