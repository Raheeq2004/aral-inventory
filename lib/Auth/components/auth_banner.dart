import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// The coloured message banner (error / warning / success).
// (Split out of auth_widgets.dart, fix 4.6.)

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
              child: AuthBanner(data: data!),
            ),
    );
  }
}

class AuthBanner extends StatelessWidget {
  const AuthBanner({super.key, required this.data});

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
