import 'dart:async';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/SharedComponents/app_haptics.dart';
import 'package:aral_project/SharedComponents/app_messages.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/StockKeeper/Step3Page/components/summary_info_cards.dart';
import 'package:aral_project/StockKeeper/Step3Page/quantity_page.dart';
import 'package:aral_project/StockKeeper/components/manual_code_sheet.dart';
import 'package:aral_project/StockKeeper/components/not_found_dialog.dart';
import 'package:aral_project/StockKeeper/components/offline_data_note.dart';
import 'package:aral_project/StockKeeper/components/scanner_view.dart';
import 'package:aral_project/StockKeeper/components/step_progress_bar.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/StockKeeper/providers/scan_flow_provider.dart';
import 'package:aral_project/StockKeeper/worker_routing.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

/// HOW LONG the camera waits before it starts reading shelf labels.
///
/// WHY: after the product is scanned this page opens at once, and the
/// camera was still pointing at the PRODUCT label. The keeper had no time to
/// move the phone to the shelf. For these seconds the camera ignores every
/// code, so the keeper can walk / aim first.
/// Want it longer or shorter? Change THIS number only (2 → 3 …).
const Duration kLocationScanDelay = Duration(seconds: 2);

/// STEP 2 — scan the QR on the rack / shelf (W4 in Figma).
///
/// Same camera as Step 1, plus the PRODUCT card underneath so the keeper
/// sees WHICH product they are placing / taking.
///
///   QR text (or typed code) → ScanFlowProvider.lookupLocation()
///     • found     → saved in the session → open Step 3 (Quantity)
///     • not found → "Location not found" dialog (W4c)
///     • offline   → red message
class ScanLocationPage extends StatefulWidget {
  const ScanLocationPage({super.key});

  @override
  State<ScanLocationPage> createState() => _ScanLocationPageState();
}

class _ScanLocationPageState extends State<ScanLocationPage> {
  // NOT final: if the camera gets stuck, _freshCamera() swaps in a new one.
  MobileScannerController _camera = _newCamera();

  /// Creates a camera controller with OUR settings. `static` → it doesn't
  /// need the page object, so it can be used in the field above.
  static MobileScannerController _newCamera() =>
      MobileScannerController(formats: const [BarcodeFormat.qrCode]);

  String? _lastCode;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _paused = false;

  /// true = the "get ready" wait is running: the camera shows its picture
  /// but every code it sees is ignored (see [_onScan]).
  bool _warmingUp = true;

  /// The clock that ends the wait after [kLocationScanDelay].
  /// `Timer` (from dart:async) = "run this function once, after this time".
  Timer? _warmUpTimer;

  @override
  void initState() {
    super.initState();
    _warmUpTimer = Timer(kLocationScanDelay, _endWarmUp);
  }

  @override
  void dispose() {
    // Always stop a Timer when the page closes, or it would still fire
    // later and try to change a page that no longer exists.
    _warmUpTimer?.cancel();
    _camera.dispose();
    super.dispose();
  }

  /// Ends the wait: by the timer, or by the keeper tapping "Scan now".
  /// Safe to call twice (the second call does nothing).
  void _endWarmUp() {
    _warmUpTimer?.cancel();
    if (!mounted || !_warmingUp) return;
    // setState → build() runs again: the dim layer and the yellow note
    // disappear, and the camera starts reading codes.
    setState(() => _warmingUp = false);
    AppHaptics.success(); // a short buzz: "the camera is ready now"
  }

  Future<void> _onScan(String code) async {
    // _warmingUp: the keeper is still moving the phone from the product to
    // the shelf → ignore everything the camera sees.
    if (_warmingUp || _paused || context.read<ScanFlowProvider>().isLooking) {
      return;
    }

    final now = DateTime.now();
    if (code == _lastCode && now.difference(_lastAt).inSeconds < 2) return;
    _lastCode = code;
    _lastAt = now;

    AppHaptics.scanned();
    await _lookup(code);
  }

  Future<void> _lookup(String code) async {
    final flow = context.read<ScanFlowProvider>();
    _paused = true;
    // true → keep [_lastCode] after this lookup, so the 2-second rule
    // ignores the SAME label: a short message (no dialog) would otherwise
    // repeat many times a second while the label is still in front.
    var keepLastCode = false;
    try {
      final status = await flow.lookupLocation(code);
      if (!mounted) return;

      switch (status) {
        case LocationStatus.found:
          AppHaptics.success();
          await _goToStep3();

        case LocationStatus.notFound:
          AppHaptics.error();
          final clean = code.trim().toUpperCase();
          final action = await showNotFoundDialog(
            context,
            title: Msg.locationNotFoundTitle,
            message: ScanFlowProvider.looksLikeLocation(clean)
                // offline → only the copy saved on the phone was searched
                ? (flow.lastUsedPhoneCopy
                      ? Msg.notInPhoneData(clean, flow.phoneCopySavedAt)
                      : Msg.shelfCodeNotRegistered(clean))
                // an ITM-… label = a PRODUCT label scanned on the shelf step
                : ScanFlowProvider.looksLikeProduct(clean)
                ? Msg.productLabelOnLocationStep(clean)
                // any other shape → not one of our shelf labels
                : Msg.notALocationCode(clean),
          );
          if (action == NotFoundAction.enterManually && mounted) {
            _paused = false;
            await _enterManually();
          }

        case LocationStatus.offline:
          // offline AND no saved copy on the phone yet
          keepLastCode = true;
          _message(Msg.noInternetNoData, error: true);

        case LocationStatus.failed:
          keepLastCode = true;
          _message(Msg.somethingWrong, error: true);
      }
    } finally {
      _paused = false;
      if (!keepLastCode) _lastCode = null;
    }
  }

  Future<void> _enterManually() async {
    _paused = true;
    final code = await showManualCodeSheet(
      context,
      title: 'Enter location code',
      label: 'Location code',
      icon: Icons.location_on_outlined,
      hint: 'WH1-B3-02',
    );
    _paused = false;
    if (code != null && mounted) await _lookup(code);
  }

  /// Opens Joud's Quantity page (Step 3). It reads the product and the
  /// location from the SAME ScanFlowProvider session.
  Future<void> _goToStep3() async {
    await _camera.stop();
    if (!mounted) return;
    await Navigator.push(
      context,
      workerPageRoute<void>(title: 'Quantity', page: const QuantityPage()),
    );
    // Back from Quantity → start the camera again, safely.
    if (mounted) await _resumeCamera();
  }

  // ---------------------------------------------------------------
  // Camera recovery (coming back from another page / "Try again")
  // ---------------------------------------------------------------

  /// Start the camera again after another page used it. First tries the
  /// SAME controller a few times; if it's still stuck → a fresh one.
  Future<void> _resumeCamera() async {
    final ok = await startCameraSafely(_camera);
    if (!ok && mounted) await _freshCamera();
  }

  /// Replaces the stuck controller with a brand-new one.
  /// setState → build() runs again → ScannerView gets the new controller
  /// → a new MobileScanner (ObjectKey) starts it automatically.
  /// The old one is then disposed (frees the camera hardware).
  Future<void> _freshCamera() async {
    final old = _camera;
    setState(() => _camera = _newCamera());
    await old.dispose();
  }

  /// A short message at the bottom (the app's one toast).
  void _message(String text, {bool error = false}) =>
      showAppSnackBar(context, text, isError: error);

  @override
  Widget build(BuildContext context) {
    // select = rebuild only when THESE values change (not on every change
    // of the provider).
    final busy = context.select<ScanFlowProvider, bool>((f) => f.isLooking);
    final ItemRow? item = context.select<ScanFlowProvider, ItemRow?>(
      (f) => f.session.item, // chosen in Step 1
    );

    return Column(
      children: [
        Expanded(
          // Stack = layers on top of each other: the camera, and (only
          // during the wait) a dim layer on top of it.
          child: Stack(
            children: [
              Positioned.fill(
                child: ScannerView(
                  controller: _camera,
                  // The text above the frame tells the keeper what to do.
                  hint: _warmingUp
                      ? 'Item found. Now aim at the shelf label'
                      : 'Scan the rack or shelf label',
                  onCode: _onScan,
                  onRetry: _freshCamera, // "Try again" on the error screen
                  busy: busy,
                ),
              ),
              // Dim layer = "the camera is not reading yet".
              // IgnorePointer: taps pass through (torch / zoom still work).
              if (_warmingUp)
                const Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(color: Colors.black38),
                  ),
                ),
            ],
          ),
        ),

        // ---- bottom panel: same as Step 1 (white, thin line on top) ----
        DecoratedBox(
          decoration: const BoxDecoration(
            color: AppTheme.surfaceColor,
            border: Border(top: BorderSide(color: AppTheme.borderColor)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.spaceLg,
                AppTheme.spaceMd,
                AppTheme.spaceLg,
                AppTheme.spaceLg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // offline → "Offline · using data saved today 10:42"
                  const OfflineDataNote(),
                  // The note is ALWAYS here (yellow while waiting, green when
                  // ready), so the panel keeps the same height and the camera
                  // frame does not jump when the wait ends.
                  _ScanReadyNote(ready: !_warmingUp, onScanNow: _endWarmUp),
                  const SizedBox(height: AppTheme.spaceMd),
                  const StepProgressBar(currentStep: 2),
                  const SizedBox(height: AppTheme.spaceMd),
                  // The product from Step 1, so the keeper sees WHICH item
                  // they are placing. `if (item != null)`: safety only.
                  if (item != null) ...[
                    SummaryInfoCard(
                      icon: Icons.qr_code_2_rounded,
                      categoryLabel: 'PRODUCT',
                      title: item.code,
                      subtitle: productSubtitle(item),
                    ),
                    const SizedBox(height: AppTheme.spaceMd),
                  ],
                  OutlinedButton.icon(
                    onPressed: busy ? null : _enterManually,
                    icon: const Icon(
                      Icons.keyboard_outlined,
                      size: AppTheme.iconMd,
                    ),
                    label: const Text('Enter code manually'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The note above the progress bar of Step 2. It has two looks:
///   • waiting → yellow: "Get ready…", a bar filling in [kLocationScanDelay]
///               and a "Scan now" button (a keeper who is already at the
///               shelf does not have to wait for the timer)
///   • ready   → green:  "Ready. Scan the shelf label", full bar
///
/// Yellow = "careful / waiting", green = "go" (same colours as the rest of
/// the app). Both looks have the SAME height on purpose (see the page).
///
/// TweenAnimationBuilder = a ready-made animation: it moves a number from
/// `begin` to `end` over `duration`, and calls `builder` on every frame with
/// the current value. No controller to create or dispose.
class _ScanReadyNote extends StatelessWidget {
  const _ScanReadyNote({required this.ready, required this.onScanNow});

  final bool ready; // false = still waiting
  final VoidCallback onScanNow; // "Scan now" tapped

  @override
  Widget build(BuildContext context) {
    final fill = ready ? AppTheme.successContainer : AppTheme.warningContainer;
    final border = ready ? AppTheme.successColor : AppTheme.warningBorder;
    final textColor = ready
        ? AppTheme.onSuccessContainer
        : AppTheme.textColorPrimary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMd,
        vertical: AppTheme.spaceSm,
      ),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: border, width: AppTheme.borderMedium),
        borderRadius: AppTheme.borderRadiusMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ready ? Icons.check_circle_outline : Icons.timer_outlined,
                size: AppTheme.iconMd,
                color: ready ? AppTheme.successColor : AppTheme.warningColor,
              ),
              const SizedBox(width: AppTheme.spaceSm),
              // Expanded → long text wraps instead of overflowing
              Expanded(
                child: Text(
                  ready
                      ? 'Ready. Scan the shelf label'
                      : 'Get ready: the camera starts in a moment',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: textColor),
                ),
              ),
              // Visibility with maintainSize: when ready, the button is
              // hidden but still takes its space, so the note keeps the
              // same height in both looks.
              Visibility(
                visible: !ready,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: TextButton(
                  onPressed: onScanNow,
                  child: const Text('Scan now'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spaceSm),
          if (ready)
                      const LinearProgressIndicator(
              value: 1,
              minHeight: 4,
              color: AppTheme.successColor,
              backgroundColor: AppTheme.surfaceColor,
            )
          else
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: kLocationScanDelay,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 4,
                color: AppTheme.warningBorder,
                backgroundColor: AppTheme.surfaceColor,
              ),
            ),
        ],
      ),
    );
  }
}