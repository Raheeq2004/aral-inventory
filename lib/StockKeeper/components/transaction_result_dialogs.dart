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
// =====================================================================

/// What the keeper chose on the success dialog.
enum SavedAction { scanNext, viewPending }

/// The success dialog (W6).
///
/// [offline] = true → cream "Saved on this phone" version + "View pending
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
    final offline = widget.offline;
    // online → green "done"; offline → cream "waiting to upload"
    final color = offline ? AppTheme.warningColor : AppTheme.successColor;

    return AlertDialog(
      icon: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: offline
              ? AppTheme.warningContainer
              : AppTheme.successColor.withValues(alpha: 0.12),
          border: offline ? Border.all(color: AppTheme.warningBorder) : null,
        ),
        child: Icon(
          offline ? Icons.cloud_upload_outlined : Icons.check_rounded,
          color: color,
          size: 30,
        ),
      ),
      title: Text(
        offline ? 'Saved on this phone' : 'Transaction saved',
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min, // only as tall as its content
        children: [
          Text(widget.summary, textAlign: TextAlign.center),
          if (offline) ...[
            const SizedBox(height: 4),
            const Text(
              'It will sync when you\'re back online.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textColorSecondary),
            ),
          ],
          if (widget.detail != null) ...[
            const SizedBox(height: 4),
            Text(
              widget.detail!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textColorSecondary,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 14),
          // The "it's closing by itself" bar: TweenAnimationBuilder animates
          // a number from 1.0 → 0.0 over autoClose and rebuilds the bar.
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: widget.autoClose,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 4,
                color: color,
                backgroundColor: AppTheme.borderColor,
              ),
            ),
          ),
        ],
      ),
      // offline: 2 buttons (left + right); online: one button on the right
      actionsAlignment: offline
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.end,
      actions: [
        if (offline)
          TextButton(
            onPressed: () => _close(SavedAction.viewPending),
            child: const Text('View pending sync'),
          ),
        FilledButton.icon(
          onPressed: () => _close(SavedAction.scanNext),
          icon: const Icon(Icons.qr_code_scanner, size: 18),
          label: const Text('Scan next'),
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
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.error, color: AppTheme.errorColor, size: 32),
      title: const Text('Not enough quantity', textAlign: TextAlign.center),
      content: Text(message, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Edit quantity'),
        ),
      ],
    ),
  );
  return edit ?? false;
}