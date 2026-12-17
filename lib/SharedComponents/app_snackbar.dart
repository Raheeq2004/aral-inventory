import 'package:aral_project/SharedComponents/app_messages.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// Shows the app's one toast (a short message at the bottom).
///
///   normal  → dark graphite bar, white text   (set by the theme)
///   success → same bar + a white check icon   (isSuccess: true)
///   Arabic text → the bar is read right-to-left (icon on the right).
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

  // An Arabic message is laid out right-to-left; English stays as before.
  final bool rtl = isArabicText(message);

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // Error → white background; otherwise null = the theme's graphite.
        backgroundColor: isError ? AppTheme.surfaceColor : null,
        // Only the error gets an outline (RoundedRectangleBorder + side).
        shape: isError
            ? const RoundedRectangleBorder(
                borderRadius: AppTheme.borderRadiusMd,
                side: BorderSide(
                  color: AppTheme.errorColor,
                  width: AppTheme.borderMedium,
                ),
              )
            : null,
        // A message with a button (e.g. Undo) stays longer so it can be hit.
        // SHORTER toasts: the old ones stayed 4 s (8 s with an Undo).
        //   plain message → 2 s, error → 3 s (a little longer to read),
        //   message with an action (Undo / Open) → 4 s.
        duration: action != null
            ? const Duration(seconds: 4)
            : (isError
                  // a long error (two lines of Arabic) needs more time to read
                  ? Duration(seconds: message.length > 60 ? 5 : 3)
                  : const Duration(seconds: 2)),
        // `persist: false` = ALWAYS close by itself when the time is up.
        // Without it, Flutter keeps a toast that has an action button (like
        // Undo) on screen until someone taps it. That was the "stays for a
        // while" problem.
        persist: false,
        action: action,
        content: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Row(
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
      ),
    );
}
