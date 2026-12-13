import 'dart:async';

import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/StockKeeper/Step2Page/scan_location_page.dart';
import 'package:aral_project/StockKeeper/components/length_picker_sheet.dart';
import 'package:aral_project/StockKeeper/components/not_found_dialog.dart';
import 'package:aral_project/StockKeeper/components/offline_data_note.dart';
import 'package:aral_project/StockKeeper/components/product_entry_sheet.dart';
import 'package:aral_project/StockKeeper/components/scanner_view.dart';
import 'package:aral_project/StockKeeper/components/step_progress_bar.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/StockKeeper/providers/offline_catalog.dart';
import 'package:aral_project/StockKeeper/providers/scan_flow_provider.dart';
import 'package:aral_project/StockKeeper/worker_routing.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // HapticFeedback (vibration)
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

/// STEP 1 — scan the product's QR label (W3 in Figma).
///
///   QR text `ITM-<id>` (or typed id / code) → ScanFlowProvider.lookupProduct()
///     • 1 row        → saved in the session → open Step 2
///                      (always the case for an ITM label)
///     • several rows → "Which length?" sheet → open Step 2
///                      (only for a typed item code / old label)
///     • no row       → "Product not found" dialog (W3c)
///     • offline      → red message
class ScanProductPage extends StatefulWidget {
  const ScanProductPage({super.key});

  @override
  State<ScanProductPage> createState() => _ScanProductPageState();
}

class _ScanProductPageState extends State<ScanProductPage> {
  // The camera controller lives here because this page decides when the
  // camera stops (while Step 2 is open) and starts again (when back).
  // NOT final: if the camera gets stuck, _freshCamera() swaps in a new one.
  MobileScannerController _camera = _newCamera();

  /// Creates a camera controller with OUR settings. `static` → it doesn't
  /// need the page object, so it can be used in the field above.
  static MobileScannerController _newCamera() => MobileScannerController(
    formats: const [BarcodeFormat.qrCode], // only QR → faster, fewer mistakes
  );

  // Ignore the SAME code read again within 2 s: the camera sees a label
  // many times per second, but we want ONE lookup per scan.
  String? _lastCode;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);

  // true while a sheet / dialog / Step 2 is open → camera reads are ignored,
  // so nothing happens "behind" what the keeper is looking at.
  bool _paused = false;

  @override
  void dispose() {
    _camera.dispose(); // free the camera when the page closes
    super.dispose();
  }

  // ---------------------------------------------------------------
  // A code arrives from the CAMERA
  // ---------------------------------------------------------------
  Future<void> _onScan(String code) async {
    if (_paused || context.read<ScanFlowProvider>().isLooking) return;

    final now = DateTime.now();
    if (code == _lastCode && now.difference(_lastAt).inSeconds < 2) return;
    _lastCode = code;
    _lastAt = now;

    unawaited(HapticFeedback.selectionClick()); // tiny tick: "I saw it"
    await _lookup(code);
  }

  // ---------------------------------------------------------------
  // The same lookup for a SCANNED or a TYPED code
  // ---------------------------------------------------------------
  /// [typed] = true when the code was typed in "Enter manually"
  /// (then a plain number like "1201" is accepted as an item id).
  Future<void> _lookup(String code, {bool typed = false}) async {
    final flow = context.read<ScanFlowProvider>();
    _paused = true; // no new scans until this one is handled
    // true → keep [_lastCode] after this lookup, so the 2-second rule
    // ignores the SAME label: a short message (no dialog) would otherwise
    // repeat many times a second while the label is still in front.
    var keepLastCode = false;
    try {
      final result = await flow.lookupProduct(code, typed: typed);
      if (!mounted) return; // the page was closed while we waited

      // switch on the enum: Dart checks that EVERY status is handled.
      switch (result.status) {
        case LookupStatus.found:
          unawaited(HapticFeedback.mediumImpact()); // clear "done" vibration
          await _goToStep2();

        case LookupStatus.chooseLength:
          // Several lengths → the keeper picks one (null = closed the sheet)
          final row = await showLengthPicker(context, result.code, result.rows);
          if (row == null || !mounted) return;
          flow.selectItem(row);
          unawaited(HapticFeedback.mediumImpact());
          await _goToStep2();

        case LookupStatus.notFound:
          unawaited(HapticFeedback.heavyImpact());
          final action = await showNotFoundDialog(
            context,
            title: 'Product not found',
            message: _notFoundMessage(
              result.code,
              typed: typed,
              // offline → we only searched the copy saved on the phone
              offline: flow.lastUsedPhoneCopy,
              savedAt: flow.phoneCopySavedAt,
            ),
          );
          if (action == NotFoundAction.enterManually && mounted) {
            _paused = false; // _enterManually pauses again itself
            await _enterManually();
          }

        case LookupStatus.invalidCode:
          // Typed text that is neither an item number nor an item code.
          unawaited(HapticFeedback.heavyImpact());
          final retry = await showNotFoundDialog(
            context,
            title: 'Check the code',
            message:
                '"${result.code}" isn\'t an item number or an item code. '
                'Type the number under the QR label (like ITM-1201) '
                'or the item code (like 2MFMF-BT128).',
          );
          // "Enter manually" → open the sheet again so they can retype
          if (retry == NotFoundAction.enterManually && mounted) {
            _paused = false;
            await _enterManually();
          }

        case LookupStatus.notOurLabel:
          keepLastCode = true;
          // A QR that isn't an ITM-… product label (supplier barcode, old
          // test label…). Short red message, the camera keeps scanning.
          unawaited(HapticFeedback.heavyImpact());
          _message(
            'This isn\'t an ARAL product label. '
            'Scan the ITM label on the product.',
            error: true,
          );

        case LookupStatus.offline:
          // Offline AND the phone has no saved copy yet (the app never
          // ran online). With a saved copy, offline scans just work.
          keepLastCode = true;
          _message(
            'No internet, and no data is saved on this phone yet. '
            'Connect once so the phone can download it.',
            error: true,
          );

        case LookupStatus.failed:
          keepLastCode = true;
          // Online, but Firebase failed / was too slow (the real error is
          // printed in the debug console).
          _message('Something went wrong. Try again.', error: true);
      }
    } finally {
      _paused = false;
      // normally: the same label can be scanned again right away
      if (!keepLastCode) _lastCode = null;
    }
  }

  /// The text of the "Product not found" dialog — says WHAT was scanned,
  /// so the keeper knows what to do next.
  String _notFoundMessage(
    String code, {
    required bool typed,
    required bool offline,
    DateTime? savedAt,
  }) {
    // a SHELF label was scanned on the product step
    if (ScanFlowProvider.looksLikeLocation(code)) {
      return '$code is a location label. Scan the label on the product first.';
    }
    // OFFLINE: we only looked in the copy saved on the phone. The item may
    // be new (added after that copy) → don't say "not registered".
    if (offline) {
      return '$code isn\'t in the data saved on this phone '
          '(item data from ${savedAtText(savedAt)}). '
          'Connect to the internet to check again.';
    }
    // a product label (or a typed number) whose id doesn't exist
    if (ScanFlowProvider.productIdFrom(code, allowBareNumber: typed) != null) {
      return 'Item $code isn\'t registered in the system. '
          'Check the label or ask your admin.';
    }
    return 'The code $code isn\'t registered in the system. '
        'Check the label or ask your admin to add it.';
  }

  // ---------------------------------------------------------------
  // "Can't scan? Enter code manually" (W3b)
  // ---------------------------------------------------------------
  Future<void> _enterManually() async {
    _paused = true;
    // The copy of items saved on the phone (Dina's OfflineCatalog): its
    // byCode() gives all rows of a code instantly → the live list.
    final catalog = context.read<OfflineCatalog>();
    await catalog.load(); // already loaded at app start → returns at once
    if (!mounted) {
      _paused = false;
      return;
    }

    final result = await showProductEntrySheet(
      context,
      // a "tear-off": passes the METHOD itself, the sheet calls it per key
      matchesFor: catalog.byCode,
      catalogReady: catalog.isReady,
    );
    _paused = false;
    if (result == null || !mounted) return; // Cancel

    final picked = result.picked;
    if (picked != null) {
      // The keeper TAPPED a row → that exact item. Look it up by its id
      // ("ITM-1201") so we use FRESH stock from Firebase when online
      // (offline → the phone copy). Same path as scanning its QR.
      final id = picked.id;
      if (id != null) {
        await _lookup(productLabel(id), typed: true);
      } else {
        // a row without an id (shouldn't happen) → use it as it is
        context.read<ScanFlowProvider>().selectItem(picked);
        unawaited(HapticFeedback.mediumImpact());
        await _goToStep2();
      }
      return;
    }

    // Confirm with typed text: an id ("1201"), or a code with no list
    // (e.g. no saved copy yet) → the normal lookup (+ "Which length?").
    await _lookup(result.typed!, typed: true);
  }

  // ---------------------------------------------------------------
  // Open Step 2 (scan location)
  // ---------------------------------------------------------------
  Future<void> _goToStep2() async {
    // Stop OUR camera: Step 2 opens its own. Two pages using the camera at
    // once can fail on some phones (and wastes battery).
    await _camera.stop();
    if (!mounted) return;
    // push() returns a Future that completes when Step 2 is CLOSED
    // (back arrow, or after the transaction is saved).
    await Navigator.push(
      context,
      workerPageRoute<void>(
        title: 'Location Scanner',
        page: const ScanLocationPage(),
      ),
    );
    // Back on Step 1 → start the camera again for the next product.
    // (Safely: Step 2 may still be releasing ITS camera at this moment.)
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

  /// A short message that does NOT stop the camera. It uses the app's one
  /// toast (dark bar; white bar with a red outline for errors), the same as
  /// every other page.
  void _message(String text, {bool error = false}) {
    showAppSnackBar(context, text, isError: error);
  }

  @override
  Widget build(BuildContext context) {
    // watch: rebuild when the provider changes (to show "Checking…").
    final busy = context.watch<ScanFlowProvider>().isLooking;

    return Column(
      children: [
        // ---- camera (takes all the space left) ----
        // (No "scan method" choice: the team decided on the phone camera
        //  only — no RFID / NFC — so the camera gets the full width.)
        Expanded(
          child: ScannerView(
            controller: _camera,
            hint: 'Point at the QR label',
            onCode: _onScan,
            onRetry: _freshCamera, // "Try again" on the camera-error screen
            busy: busy,
          ),
        ),

        // ---- bottom panel: steps + manual entry ----
        // White, with a thin line on top (like the pinned bars of the admin
        // pages). SafeArea: keep it above the phone's own navigation bar.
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
                  const StepProgressBar(currentStep: 1),
                  const SizedBox(height: AppTheme.spaceMd),
                  // A real button (48 px tall) instead of a text link: easy
                  // to hit with gloves. The theme's outlined button.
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
