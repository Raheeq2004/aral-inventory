import 'package:aral_project/SharedComponents/app_messages.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The 2 buttons of the "not found" dialog.
enum NotFoundAction { enterManually, scanAgain }

/// "Product not found" (W3c) / "Location not found" (W4c).
/// ONE dialog for both: only the title and message change.
///
/// Returns what the keeper tapped. Tapping outside = scan again.
Future<NotFoundAction> showNotFoundDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final action = await showDialog<NotFoundAction>(
    context: context,
    builder: (context) {
      final TextTheme text = Theme.of(context).textTheme;

      // The white box, its corners and its padding come from the theme
      // (dialogTheme in theme.dart): nothing is set by hand here.
      // Arabic dialog → read right-to-left (the buttons keep their order).
      return Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          // Error rule of the app: RED outline + red icon, never a red fill.
          icon: Container(
            width: AppTheme.badgeMd + AppTheme.spaceXs, // 48
            height: AppTheme.badgeMd + AppTheme.spaceXs,
            decoration: BoxDecoration(
              borderRadius: AppTheme.borderRadiusMd, // use borderRadiusSm for the small 24-px ones
              border: Border.all(
                color: AppTheme.errorColor,
                width: AppTheme.borderThick,
              ),
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              color: AppTheme.errorColor,
              size: AppTheme.iconLg,
            ),
          ),
          title: Text(
            title,
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: text.bodyMedium,
          ),
          // The two buttons are stacked, full width: easy to hit with gloves.
          // "Scan again" is first because it is the usual choice.
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            SizedBox(
              width: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        Navigator.pop(context, NotFoundAction.scanAgain),
                    icon: const Icon(
                      Icons.qr_code_scanner,
                      size: AppTheme.iconMd,
                    ),
                    label: const Text(Msg.scanAgain),
                  ),
                  const SizedBox(height: AppTheme.spaceSm),
                  OutlinedButton.icon(
                    onPressed: () =>
                        Navigator.pop(context, NotFoundAction.enterManually),
                    icon: const Icon(
                      Icons.keyboard_outlined,
                      size: AppTheme.iconMd,
                    ),
                    label: const Text(Msg.enterManually),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
  // `??` → if the dialog was closed by tapping outside, it returns null;
  // we treat that as "scan again".
  return action ?? NotFoundAction.scanAgain;
}
