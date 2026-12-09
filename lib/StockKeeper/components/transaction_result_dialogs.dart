import 'dart:async';

import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// =====================================================================
// The 2 dialogs shown after "Submit transaction" (Figma W6 and W7).
//
//   showSavedDialog       → success (online "Saved" / offline "Saved on
//                           this phone"). Closes BY ITSELF after 2 s.
//   showNotEnoughDialog   → the server refused an OUT (stock changed).
//
// Colour rules of the app (same as the snackbars and status chips):
//   • done    → solid green circle with a white tick
//   • waiting → YELLOW outline + yellow icon on white
//   • error   → RED outline + red icon on white (never a red fill)
// The white box, its corners and its padding come from the theme
// (dialogTheme in theme.dart): nothing is set by hand on the dialog.
// =====================================================================

/// What the keeper chose on the success dialog.
enum SavedAction { scanNext, viewPending }

/// The success dialog (W6).
///
/// [offline] = true → yellow "Saved on this phone" version + "View pending
/// sync" button. [summary] is the sentence, e.g.
/// "+20 pcs of 2MFMF-BT128 (6 m) added to WH1-B3-02."
///
/// It closes by itself after [autoClose] (default 2 s) → returns
/// [SavedAction.scanNext]. The keeper can also tap a button first.
Future<SavedAction> showSavedDialog(
  BuildContext context, {
  required bool offline,
  required String summary,
  String? detail, // small grey line: "In stock now: 215" / "3 waiting to sync"
  Duration autoClose = const Duration(seconds: 2),
}) async {
  // A strong vibration: the keeper FEELS it, even without looking.
  HapticFeedback.heavyImpact();

  final action = await showDialog<SavedAction>(
    context: context,
    barrierDismissible: true, // tapping outside = "Scan next"
    builder: (_) => _SavedDialog(
      offline: offline,
      summary: summary,
      detail: detail,
      autoClose: autoClose,
    ),
  );
  // null = closed by tapping outside / back button → same as "Scan next"
  return action ?? SavedAction.scanNext;
}

/// The round icon on top of a dialog. [filled] = solid green circle with
/// a white icon; otherwise a white circle with a coloured outline.
class _DialogIcon extends StatelessWidget {
  const _DialogIcon({
    required this.icon,
    required this.color,
    this.filled = false,
  });

  final IconData icon;
  final Color color; // outline + icon colour (fill colour when [filled])
  final bool filled;

  @override
  Widget build(BuildContext context) {
    const double size = AppTheme.badgeMd + AppTheme.spaceXs; // 48
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: AppTheme
            .borderRadiusMd, // use borderRadiusSm for the small 24-px ones

        color: filled ? color : AppTheme.surfaceColor,
        border: filled
            ? null
            : Border.all(color: color, width: AppTheme.borderThick),
      ),
      child: Icon(
        icon,
        color: filled ? AppTheme.surfaceColor : color,
        size: AppTheme.iconLg,
      ),
    );
  }
}

class _SavedDialog extends StatefulWidget {
  const _SavedDialog({
    required this.offline,
    required this.summary,
    required this.detail,
    required this.autoClose,
  });

  final bool offline;
  final String summary;
  final String? detail;
  final Duration autoClose;

  @override
  State<_SavedDialog> createState() => _SavedDialogState();
}

class _SavedDialogState extends State<_SavedDialog> {
  Timer? _timer; // closes the dialog after autoClose

  @override
  void initState() {
    super.initState();
    // Timer(duration, callback) = "run this ONCE, later".
    _timer = Timer(widget.autoClose, () => _close(SavedAction.scanNext));
  }

  @override
  void dispose() {
    _timer?.cancel(); // closed early by a button → stop the timer
    super.dispose();
  }

  /// Closes the dialog ONCE (a button tap and the timer could both fire).
  void _close(SavedAction action) {
    _timer?.cancel();
    if (mounted) Navigator.of(context).pop(action);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final offline = widget.offline;

    return AlertDialog(
      icon: offline
          ? const _DialogIcon(
              icon: Icons.cloud_upload_outlined,
              color: AppTheme.warningBorder,
            )
          : const _DialogIcon(
              icon: Icons.check_rounded,
              color: AppTheme.primaryColor,
              filled: true,
            ),
      title: Text(
        offline ? 'Saved on this phone' : 'Transaction saved',
        textAlign: TextAlign.center,
        style: text.titleLarge,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min, // only as tall as its content
        children: [
          Text(
            widget.summary,
            textAlign: TextAlign.center,
            style: text.bodyLarge,
          ),
          if (offline) ...[
            const SizedBox(height: AppTheme.spaceXs),
            Text(
              'It will sync when you\'re back online.',
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
          ],
          if (widget.detail != null) ...[
            const SizedBox(height: AppTheme.spaceXs),
            Text(
              widget.detail!,
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
          ],
          const SizedBox(height: AppTheme.spaceLg),
          // The "it's closing by itself" bar: TweenAnimationBuilder animates
          // a number from 1.0 → 0.0 over autoClose and rebuilds the bar.
          ClipRRect(
            borderRadius: AppTheme.borderRadiusFull,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: widget.autoClose,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: AppTheme.spaceXs,
                color: offline ? AppTheme.warningBorder : AppTheme.primaryColor,
                backgroundColor: AppTheme.borderColor,
              ),
            ),
          ),
        ],
      ),
      // Full-width buttons, one under the other: easy to hit with gloves.
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: () => _close(SavedAction.scanNext),
                icon: const Icon(Icons.qr_code_scanner, size: AppTheme.iconMd),
                label: const Text('Scan next'),
              ),
              // Only offline: a way to look at what is waiting.
              if (offline) ...[
                const SizedBox(height: AppTheme.spaceSm),
                OutlinedButton(
                  onPressed: () => _close(SavedAction.viewPending),
                  child: const Text('View pending sync'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The "Not enough quantity" dialog (W7): the server refused an OUT
/// because the real stock is lower (another keeper took some meanwhile).
///
/// Returns true if the keeper tapped "Edit quantity" (the page can then
/// put the cursor in the quantity field). Nothing was saved either way.
Future<bool> showNotEnoughDialog(
  BuildContext context, {
  required String locationText, // e.g. "WH1-B3-02"
  int? available,
  int? requested,
  String? fallbackMessage, // used if the numbers are unknown
}) async {
  HapticFeedback.heavyImpact();

  final message = (available != null && requested != null)
      ? 'Only $available pcs are available at $locationText. '
            'You tried to take out $requested.'
      : (fallbackMessage ?? 'There isn\'t enough stock for this quantity.');

  final edit = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final TextTheme text = Theme.of(dialogContext).textTheme;

      return AlertDialog(
        // Error rule of the app: RED outline + red icon, never a red fill.
        icon: const _DialogIcon(
          icon: Icons.error_outline_rounded,
          color: AppTheme.errorColor,
        ),
        title: Text(
          'Not enough quantity',
          textAlign: TextAlign.center,
          style: text.titleLarge,
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: text.bodyMedium,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // "Edit quantity" first: it is the usual choice.
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Edit quantity'),
                ),
                const SizedBox(height: AppTheme.spaceSm),
                OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
  return edit ?? false;
}
