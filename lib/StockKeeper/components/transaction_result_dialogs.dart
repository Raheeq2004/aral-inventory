import 'dart:async';

import 'package:aral_project/SharedComponents/app_messages.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// =====================================================================
// The 2 dialogs shown after "Submit transaction" (Figma W6 and W7).
//
//   showSavedDialog       → success (online "Saved" / offline "Saved on
//                           this phone"). Closes BY ITSELF after 2 s.
//   showNotEnoughDialog   → the server refused an OUT (stock changed).
// All the texts are Arabic and come from Msg (app_messages.dart).
//
// No icon on top: the title and the colours say what happened
// (green + / red − quantity, yellow bar when saved offline).
// The white box, its corners and its padding come from the theme
// (dialogTheme in theme.dart): nothing is set by hand on the dialog.
// =====================================================================

/// What the keeper chose on the success dialog.
enum SavedAction { scanNext, viewPending }

/// The success dialog (W6).
///
/// Shows the quantity big (green + for IN, red − for OUT), the type, and
/// three labelled rows: item, location, and stock before → after (online)
/// or how many saves are waiting (offline).
///
/// It closes by itself after [autoClose] (default 2 s) → returns
/// [SavedAction.scanNext]. The keeper can also tap a button first.
Future<SavedAction> showSavedDialog(
  BuildContext context, {
  required bool offline,
  required String direction, // 'IN' or 'OUT'
  required int quantity,
  required String itemText, // "2MFMF-BT128 · 6 m"
  required String location, // "WH1-B3-02"
  String? typeLabel, // "مرتجع"
  int? stockBefore, // online only
  int? stockAfter, // online only
  int? waitingCount, // offline only
  Duration autoClose = const Duration(seconds: 2),
}) async {
  // A quiet, short vibration = "the transaction was saved". It is softer
  // than the error one (showNotEnoughDialog uses heavyImpact), so the keeper
  // can tell success from failure without looking at the screen.
  unawaited(HapticFeedback.mediumImpact());

  final action = await showDialog<SavedAction>(
    context: context,
    builder: (_) => _SavedDialog(
      offline: offline,
      direction: direction,
      quantity: quantity,
      itemText: itemText,
      location: location,
      typeLabel: typeLabel,
      stockBefore: stockBefore,
      stockAfter: stockAfter,
      waitingCount: waitingCount,
      autoClose: autoClose,
    ),
  );
  // null = closed by tapping outside / back button → same as "Scan next"
  return action ?? SavedAction.scanNext;
}

class _SavedDialog extends StatefulWidget {
  const _SavedDialog({
    required this.offline,
    required this.direction,
    required this.quantity,
    required this.itemText,
    required this.location,
    required this.typeLabel,
    required this.stockBefore,
    required this.stockAfter,
    required this.waitingCount,
    required this.autoClose,
  });

  final bool offline;
  final String direction;
  final int quantity;
  final String itemText;
  final String location;
  final String? typeLabel;
  final int? stockBefore;
  final int? stockAfter;
  final int? waitingCount;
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
    final bool offline = widget.offline;
    final bool isIn = widget.direction == 'IN';
    final TextStyle? strong = text.titleSmall?.copyWith(
      color: AppTheme.textColorPrimary,
    );

    // Stock: "195 → 215 pcs" (or just "215 pcs" if "before" is unknown).
    final Widget stockValue = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.stockBefore != null) ...[
          Text('${widget.stockBefore}', style: text.bodyMedium),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppTheme.spaceXs),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: AppTheme.iconSm,
              color: AppTheme.textColorSecondary,
            ),
          ),
        ],
        Text('${widget.stockAfter ?? '—'} ${Msg.pcs}', style: strong),
      ],
    );

    // Arabic texts → the whole dialog is read right-to-left.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min, // only as tall as its content
          children: [
            // 1) small title
            Text(
              offline ? Msg.savedOnPhone : Msg.transactionSaved,
              style: text.bodyMedium,
            ),
            const SizedBox(height: AppTheme.spaceXs),

            // 2) the BIG number: +20 (green) / −20 (red)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${isIn ? '+' : '−'}${widget.quantity}',
                    style: text.displaySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isIn ? AppTheme.successColor : AppTheme.errorColor,
                    ),
                  ),
                  TextSpan(text: ' ${Msg.pcs}', style: text.titleMedium),
                ],
              ),
            ),

            // 3) "وارد · مرتجع · SRT"
            Text(
              [
                isIn ? 'وارد' : 'صادر',
                if (widget.typeLabel != null && widget.typeLabel!.isNotEmpty)
                  widget.typeLabel!,
              ].join(' · '),
              style: text.bodyMedium,
            ),
            const SizedBox(height: AppTheme.spaceLg),

            // 4) the labelled rows, on a soft grey panel
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMd),
              decoration: const BoxDecoration(
                color: AppTheme.backgroundColor,
                borderRadius: AppTheme.borderRadiusMd,
              ),
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.qr_code_2_rounded,
                    label: Msg.rowItem,
                    value: Text(
                      widget.itemText,
                      style: strong,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Divider(height: 1),
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    label: Msg.rowLocation,
                    value: Text(widget.location, style: strong),
                  ),
                  const Divider(height: 1),
                  offline
                      ? _InfoRow(
                          icon: Icons.cloud_upload_outlined,
                          label: Msg.rowSync,
                          value: Text(
                            Msg.waiting(widget.waitingCount ?? 1),
                            style: strong,
                          ),
                        )
                      : _InfoRow(
                          icon: Icons.inventory_2_outlined,
                          label: Msg.rowStock,
                          value: stockValue,
                        ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.spaceLg),

            // 5) the "it's closing by itself" bar: TweenAnimationBuilder
            // animates a number from 1.0 → 0.0 over autoClose.
            ClipRRect(
              borderRadius: AppTheme.borderRadiusFull,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 1, end: 0),
                duration: widget.autoClose,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: AppTheme.spaceXs,
                  color: offline
                      ? AppTheme.warningBorder
                      : AppTheme.primaryColor,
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
                  icon: const Icon(
                    Icons.qr_code_scanner,
                    size: AppTheme.iconMd,
                  ),
                  label: const Text(Msg.scanNext),
                ),
                // Only offline: a way to look at what is waiting.
                if (offline) ...[
                  const SizedBox(height: AppTheme.spaceSm),
                  OutlinedButton(
                    onPressed: () => _close(SavedAction.viewPending),
                    child: const Text(Msg.viewPending),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One labelled row of the saved dialog:  [icon] Label ........ value
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceSm),
      child: Row(
        children: [
          Icon(icon, size: AppTheme.iconMd, color: AppTheme.textColorSecondary),
          const SizedBox(width: AppTheme.spaceSm),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(width: AppTheme.spaceMd),
          // The value sits on the right; a long item code is cut with "…".
          Expanded(
            // centerEnd (not centerRight): the value stays at the END of the row
            // in both directions.
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: value,
            ),
          ),
        ],
      ),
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
  int? requested, // if the numbers are unknown, a general sentence is shown
}) async {
  unawaited(HapticFeedback.heavyImpact());

  // The sentence lives in Msg (all texts in one file).
  final message = Msg.notEnoughAtLocation(
    location: locationText,
    available: available,
    requested: requested,
  );

  final edit = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final TextTheme text = Theme.of(dialogContext).textTheme;

      return Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          // Error rule of the app: RED outline + red icon, never a red fill.
          title: Text(
            Msg.notEnoughTitle,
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
                    child: const Text(Msg.editQuantity),
                  ),
                  const SizedBox(height: AppTheme.spaceSm),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text(Msg.cancel),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
  return edit ?? false;
}