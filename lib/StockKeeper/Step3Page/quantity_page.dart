import 'dart:async';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/Models/transaction_types.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/SharedComponents/direction_segmented_button.dart';
import 'package:aral_project/SharedComponents/offline_banner.dart';
import 'package:aral_project/SharedComponents/quantity_validator.dart';
import 'package:aral_project/SharedComponents/transaction_type_dropdown.dart';
import 'package:aral_project/StockKeeper/PendingSyncPage/pending_sync_page.dart';
import 'package:aral_project/StockKeeper/Step3Page/components/quick_add_button.dart';
import 'package:aral_project/StockKeeper/Step3Page/components/summary_info_cards.dart';
import 'package:aral_project/StockKeeper/components/step_progress_bar.dart';
import 'package:aral_project/StockKeeper/components/transaction_result_dialogs.dart';
import 'package:aral_project/StockKeeper/models/pending_transaction.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/StockKeeper/models/scan_session.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';
import 'package:aral_project/StockKeeper/providers/scan_flow_provider.dart';
import 'package:aral_project/StockKeeper/providers/transaction_pusher.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class QuantityPage extends StatefulWidget {
  const QuantityPage({super.key});

  @override
  State<QuantityPage> createState() => _QuantityPageState();
}

class _QuantityPageState extends State<QuantityPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  String _selectedOperation = 'IN';
  late String _selectedType = _defaultLabelFor(_selectedOperation);
  final TextEditingController _quantityController = TextEditingController(
    text: '1',
  );

  final FocusNode _quantityFocus = FocusNode();

  bool _isSubmitting = false;
  bool _submitLock = false;
  late bool _online;
  StreamSubscription<bool>? _connectionSub;

  String _defaultLabelFor(String direction) {
    final code = defaultTypeFor(direction);
    return typeByCode(code)?.label ?? code;
  }

  @override
  void initState() {
    super.initState();
    _online = ConnectivityService.instance.isOnline.value;
    unawaited(ConnectivityService.instance.checkInitialConnection());
    _connectionSub = ConnectivityService.instance.onConnectivityChanged.listen((
      isOnline,
    ) {
      if (!mounted) return;
      setState(() => _online = isOnline);
    });
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _quantityFocus.dispose();
    unawaited(_connectionSub?.cancel());
    super.dispose();
  }

  void _updateQuantity(int delta, {int? maxStock}) {
    final int current = int.tryParse(_quantityController.text) ?? 0;
    int updated = current + delta;
    if (updated < 1) updated = 1;
    if (_selectedOperation == 'OUT' &&
        _online &&
        maxStock != null &&
        updated > maxStock) {
      updated = maxStock > 0 ? maxStock : 1;
    }
    setState(() {
      _quantityController.text = updated.toString();
    });
  }

  Future<void> _submit(ItemRow? item, String? location) async {
    if (_isSubmitting || _submitLock) return;
    _submitLock = true;

    if (item == null || location == null) {
      _submitLock = false;
      showAppSnackBar(
        context,
        'Missing product or location. Scan again.',
        isError: true,
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      _submitLock = false;
      return;
    }

    final int qty = int.parse(_quantityController.text.trim());

    if (_selectedOperation == 'OUT' && _online && qty > item.quantity) {
      _submitLock = false;
      await _showNotEnough(location, available: item.quantity, requested: qty);
      return;
    }

    setState(() => _isSubmitting = true);

    final pending = context.read<PendingSyncProvider>();
    final flow = context.read<ScanFlowProvider>();
    final navigator = Navigator.of(context);
    final itemLabel = '${item.code} (${lengthText(item.length)})';

    final isIn = _selectedOperation == 'IN';
    final stockAfter = item.quantity + (isIn ? qty : -qty);

    // Saved on the phone FIRST, so it is never lost, whatever happens next.
    final t = PendingTransaction(
      id: FirebaseDatabase.instance.ref().push().key!,
      itemName: itemLabel,
      direction: _selectedOperation,
      quantity: qty,
      location: location,
      savedAt: DateTime.now(),
      item: item,
      type: _selectedType,
    );
    pending.add(t);

    try {
      var sent = false;
      if (_online) {
        try {
          // THE one place that sends a transaction (transaction_pusher.dart):
          // the offline sync uses the same function later.
          await sendTransaction(
            txData: context.read<TransactionData>(),
            auth: context.read<StaffAuthService>(),
            t: t,
          );
          pending.markSynced(t.id);
          sent = true;
        } on InsufficientStockException {
          pending.remove(t.id); // refused for good: don't retry it later
          rethrow; // -> the "Not enough quantity" dialog below
        } catch (_) {
          // Timeout / connection problem: it stays in the waiting list and
          // syncs later. The clientId stops it from being saved twice.
        }
      }

      if (!mounted) return;
      final action = await showSavedDialog(
        context,
        offline: !sent,
        direction: _selectedOperation,
        quantity: qty,
        itemText: '${item.code} · ${lengthText(item.length)}',
        location: location,
        typeLabel: typeDisplay(_selectedType, _selectedOperation),
        stockBefore: sent ? item.quantity : null,
        stockAfter: sent ? stockAfter : null,
        waitingCount: sent ? null : pending.waitingCount,
      );
      _finish(flow, navigator, action);
    } on InsufficientStockException catch (e) {
      if (mounted) {
        await _showNotEnough(
          location,
          available: e.available,
          requested: e.requested,
          fallbackMessage: e.message,
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(
          context,
          'Could not save transaction. Try again.',
          isError: true,
        );
      }
    } finally {
      _submitLock = false;
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _finish(
    ScanFlowProvider flow,
    NavigatorState navigator,
    SavedAction action,
  ) {
    flow.reset();
    navigator.popUntil((route) => route.isFirst);
    if (action == SavedAction.viewPending) {
      navigator.push(PendingSyncPage.route());
    }
  }

  Future<void> _showNotEnough(
    String location, {
    int? available,
    int? requested,
    String? fallbackMessage,
  }) async {
    final edit = await showNotEnoughDialog(
      context,
      locationText: location,
      available: available,
      requested: requested,
      fallbackMessage: fallbackMessage,
    );
    if (!edit || !mounted) return;
    _quantityFocus.requestFocus();
    _quantityController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _quantityController.text.length,
    );
  }

  /// true while a save is running: every control is locked meanwhile.
  bool get _busy => _isSubmitting || _submitLock;

  @override
  Widget build(BuildContext context) {
    // The text styles come from the theme (theme.dart), not typed by hand.
    final TextTheme text = Theme.of(context).textTheme;

    // `select` = rebuild this page only when the SESSION changes (not on
    // every other change of the provider).
    final session = context.select<ScanFlowProvider, ScanSession>(
      (flow) => flow.session,
    );
    final ItemRow? item = session.item;
    final String? location = session.locationCode;
    final int? availableStock = item?.quantity;

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.spaceLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StepProgressBar(currentStep: 3),
                  const SizedBox(height: AppTheme.spaceLg),

                  if (!_online)
                    const OfflineBanner(
                      message: 'Transaction will be saved on this phone and synced when back online.',
                    ),

                  // Product + Location in ONE box (was two boxes with two
                  // green ticks). productSubtitle already ends with
                  // "· 177 in stock", so no separate stock row is needed.
                  SummaryInfoPanel(
                    rows: [
                      SummaryInfoRow(
                        icon: Icons.qr_code_2_rounded,
                        categoryLabel: 'PRODUCT',
                        title: item?.code ?? '—',
                        subtitle: item == null ? '' : productSubtitle(item),
                      ),
                      SummaryInfoRow(
                        icon: Icons.location_on_outlined,
                        categoryLabel: 'LOCATION',
                        title: location == null ? '—' : locationTitle(location),
                        subtitle: location ?? '',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTheme.spaceLg),

                  Text('Operation', style: text.labelLarge),
                  const SizedBox(height: AppTheme.spaceSm),
                  DirectionSegmentedButton(
                    value: _selectedOperation,
                    onChanged: _busy
                        ? null
                        : (val) {
                            setState(() {
                              _selectedOperation = val;
                              _selectedType = _defaultLabelFor(val);
                            });
                            _formKey.currentState?.validate();
                          },
                  ),
                  const SizedBox(height: AppTheme.spaceLg),

                  TransactionTypeDropdown(
                    direction: _selectedOperation,
                    value: _selectedType,
                    enabled: !_busy,
                    onChanged: (label) {
                      if (label != null) {
                        setState(() => _selectedType = label);
                      }
                    },
                  ),
                  const SizedBox(height: AppTheme.spaceLg),

                  Text('Quantity', style: text.labelLarge),
                  const SizedBox(height: AppTheme.spaceSm),

                  // − [ 101 pcs ] +
                  // crossAxisAlignment.start: when the red error text
                  // appears UNDER the field, the round buttons stay put.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _RoundStepButton(
                        icon: Icons.remove,
                        tooltip: 'Less',
                        onPressed: _busy
                            ? null
                            : () =>
                                  _updateQuantity(-1, maxStock: availableStock),
                      ),
                      const SizedBox(width: AppTheme.spaceMd),
                      Expanded(
                        child: TextFormField(
                          controller: _quantityController,
                          focusNode: _quantityFocus,
                          readOnly: _busy,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          // 18 bold (was 22): smaller, like the buttons.
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          // Fill, borders and the green focus line come
                          // from the theme. Only the height is set here.
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: AppTheme.spaceMd,
                              horizontal: AppTheme.spaceMd,
                            ),
                            errorMaxLines: 2,
                            suffixText: 'pcs',
                            suffixStyle: text.bodyMedium,
                          ),
                          validator: (value) => validateTransactionQuantity(
                            value,
                            direction: _selectedOperation,
                            availableStock: availableStock,
                            enforceStockLimit: _online,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppTheme.spaceMd),
                      _RoundStepButton(
                        icon: Icons.add,
                        tooltip: 'More',
                        onPressed: _busy
                            ? null
                            : () =>
                                  _updateQuantity(1, maxStock: availableStock),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTheme.spaceMd),

                  // +10 +50 +100 +150 (no "Quick add:" label: the + sign
                  // already says what they do).
                  Wrap(
                    spacing: AppTheme.spaceSm,
                    runSpacing: AppTheme.spaceSm,
                    children: [
                      for (final step in const [10, 50, 100, 150])
                        QuickAddButton(
                          label: '+$step',
                          onTap: _busy
                              ? null
                              : () => _updateQuantity(
                                  step,
                                  maxStock: availableStock,
                                ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ---- pinned bottom bar: white, thin line on top ----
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
                // The theme's FilledButton (48 px, 8 px corners): no manual
                // colours, shape or height any more.
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : () => _submit(item, location),
                    icon: _busy
                        ? const SizedBox(
                            width: AppTheme.iconMd - 2,
                            height: AppTheme.iconMd - 2,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.textColorPrimary,
                            ),
                          )
                        : const Icon(
                            Icons.check_rounded,
                            size: AppTheme.iconMd,
                          ),
                    label: Text(_busy ? 'Submitting…' : 'Submit transaction'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The round − and + buttons next to the quantity.
///
/// 44 px (they were 56): white, dark outline, dark icon. OutlinedButton
/// already has the right look and the press animation; we only make it
/// round and small. `fixedSize` = exactly this width and height.
class _RoundStepButton extends StatelessWidget {
  const _RoundStepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed; // null = disabled

  static const double _size = 44;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          fixedSize: const Size.square(_size),
          minimumSize: const Size.square(_size),
          padding: EdgeInsets.zero,
        ),
        child: Icon(icon, size: AppTheme.iconLg - 2),
      ),
    );
  }
}