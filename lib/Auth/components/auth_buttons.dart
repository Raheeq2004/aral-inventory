import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// Buttons and links: primary, Google, divider, footer link, text link.
// (Split out of auth_widgets.dart, fix 4.6.)

// ─────────────────────────────────────────────────────────────────────────────
// Buttons and small bits
// ─────────────────────────────────────────────────────────────────────────────

/// A small dark spinner for buttons that are busy.
class AuthButtonSpinner extends StatelessWidget {
  const AuthButtonSpinner({super.key});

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
        ),
        child: loading
            ? const AuthButtonSpinner()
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

/// "Continue with Google": white pill with a grey outline.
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
          // AURORA: a soft grey outline (it was black).
          side: const BorderSide(
            color: AppTheme.greyColor,
            width: AppTheme.borderMedium,
          ),
        ),
        child: loading
            ? const AuthButtonSpinner()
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
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppTheme.textColorSecondary),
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
