import 'package:aral_project/Admin/Models/item_row.dart';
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
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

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
  static MobileScannerController _newCamera() => MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
  );

  String? _lastCode;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _paused = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  Future<void> _onScan(String code) async {
    if (_paused || context.read<ScanFlowProvider>().isLooking) return;

    final now = DateTime.now();
    if (code == _lastCode && now.difference(_lastAt).inSeconds < 2) return;
    _lastCode = code;
    _lastAt = now;

    HapticFeedback.selectionClick();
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
          HapticFeedback.mediumImpact();
          await _goToStep3();

        case LocationStatus.notFound:
          HapticFeedback.heavyImpact();
          final clean = code.trim().toUpperCase();
          final action = await showNotFoundDialog(
            context,
            title: 'Location not found',
            message: ScanFlowProvider.looksLikeLocation(clean)
                // offline → only the copy saved on the phone was searched
                ? (flow.lastUsedPhoneCopy
                      ? '$clean isn\'t in the data saved on this phone '
                            '(saved ${savedAtText(flow.phoneCopySavedAt)}). '
                            'Connect to the internet to check again.'
                      : 'The code $clean isn\'t registered in the system. '
                            'Check the shelf label or ask your admin to add it.')
                // an ITM-… label = a PRODUCT label scanned on the shelf step
                : ScanFlowProvider.looksLikeProduct(clean)
                ? '$clean is a product label. '
                      'Scan the label on the rack or shelf.'
                // any other shape → not one of our shelf labels
                : '$clean isn\'t a location code. '
                      'Scan the label on the rack or shelf.',
          );
          if (action == NotFoundAction.enterManually && mounted) {
            _paused = false;
            await _enterManually();
          }

        case LocationStatus.offline:
          // offline AND no saved copy on the phone yet
          keepLastCode = true;
          _message(
            'No internet, and no data is saved on this phone yet. '
            'Connect once so the phone can download it.',
            error: true,
          );

        case LocationStatus.failed:
          keepLastCode = true;
          _message('Something went wrong. Try again.', error: true);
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
      MaterialPageRoute(
        builder: (_) =>
            const WorkerRouting(title: 'Quantity', child: QuantityPage()),
      ),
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
          child: ScannerView(
            controller: _camera,
            hint: 'Scan the rack or shelf label',
            onCode: _onScan,
            onRetry: _freshCamera, // "Try again" on the camera-error screen
            busy: busy,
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
