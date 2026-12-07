import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// Shows the app's one toast (a short message at the bottom).
///
///   normal  → dark graphite bar, white text   (set by the theme)
///   success → same bar + a white check icon   (isSuccess: true)
///   error   → WHITE bar with a RED outline, a red alert icon and DARK text
///             (red is only on the border + icon, never a solid red block)
///
/// Existing calls keep working: showAppSnackBar(context, 'text') and
/// showAppSnackBar(context, 'text', isError: true, action: ...).
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  bool isSuccess = false,
  SnackBarAction? action,
}) {
  // After an `await`, the screen may be gone; touching it would crash.
  if (!context.mounted) return;

  final TextTheme text = Theme.of(context).textTheme;

  // The icon is optional: only success and error get one.
  final IconData? icon = isError
      ? Icons.error_outline_rounded
      : (isSuccess ? Icons.check_rounded : null);
  final Color iconColor = isError ? AppTheme.errorColor : AppTheme.surfaceColor;
  final Color textColor = isError
      ? AppTheme.textColorPrimary
      : AppTheme.surfaceColor;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // Error → white background; otherwise null = the theme's graphite.
        backgroundColor: isError ? AppTheme.surfaceColor : null,
        // Only the error gets an outline (RoundedRectangleBorder + side).
        shape: isError
            ? RoundedRectangleBorder(
                borderRadius: AppTheme.borderRadiusMd,
                side: const BorderSide(
                  color: AppTheme.errorColor,
                  width: AppTheme.borderMedium,
                ),
              )
            : null,
        // A message with a button (e.g. Undo) stays longer so it can be hit.
        duration: action != null
            ? const Duration(seconds: 8)
            : const Duration(seconds: 4),
        action: action,
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: AppTheme.iconMd, color: iconColor),
              const SizedBox(width: AppTheme.spaceMd),
            ],
            Expanded(
              child: Text(
                message,
                style: text.labelLarge?.copyWith(color: textColor),
              ),
            ),
          ],
        ),
      ),
    );
}
