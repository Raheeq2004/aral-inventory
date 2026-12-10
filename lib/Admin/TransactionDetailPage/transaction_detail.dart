import 'dart:async'; // TimeoutException

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/Models/transaction_types.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/SharedComponents/direction_badge.dart';
import 'package:aral_project/SharedComponents/direction_segmented_button.dart';
import 'package:aral_project/SharedComponents/offline_banner.dart';
import 'package:aral_project/SharedComponents/quantity_validator.dart';
import 'package:aral_project/SharedComponents/status_chip.dart';
import 'package:aral_project/SharedComponents/transaction_type_dropdown.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // FilteringTextInputFormatter
// `show DateFormat` = import ONLY DateFormat from intl.
// (intl also has a class named TextDirection, which would clash with
//  Flutter's TextDirection used for right-to-left Arabic text.)
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:provider/provider.dart'; // context.read<TransactionData>()

/// STATEFUL: the fields change while the admin edits, and we show a
/// spinner while saving.
class TransactionDetailPage extends StatefulWidget {
  const TransactionDetailPage({super.key, required this.transaction});

  final TransactionModel transaction;

  @override
  State<TransactionDetailPage> createState() => _TransactionDetailPageState();
}

class _TransactionDetailPageState extends State<TransactionDetailPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _locationCtrl;
  late final TextEditingController _qtyCtrl;

  late String _direction; // 'IN' or 'OUT'
  String? _type;
  late String _originalType;

  bool _isSaving = false;
  late bool _online;

  StreamSubscription<bool>? _connectionSub;

  ItemRow? _itemRow;
  bool _loadingItem = true;
  String? _locationError;

  TransactionModel get tx => widget.transaction;

  String _resolveTypeLabel(String? stored, String direction) {
    final raw = (stored ?? '').trim();
    if (raw.isNotEmpty) {
      final allTypes = <TransactionType>[
        ...kTransactionTypes,
        ...kRetiredTypes,
        kReversalType,
      ];
      for (final t in allTypes) {
        if (t.label == raw) return t.label;
      }

      final byCode = typeByCode(raw);
      if (byCode != null) return byCode.label;
    }

    final normalizedCode = normalizeType(raw, direction);
    return typeByCode(normalizedCode)?.label ?? normalizedCode;
  }

  @override
  void initState() {
    super.initState();
    _locationCtrl = TextEditingController(text: tx.locationCode);
    _qtyCtrl = TextEditingController(text: tx.quantity.toString());
    _direction = tx.direction;
    _originalType = _resolveTypeLabel(tx.type, tx.direction);
    _type = _originalType;
    _online = ConnectivityService.instance.isOnline.value;
    _loadItem();
    _listenToConnection();
  }

  void _listenToConnection() {
    unawaited(ConnectivityService.instance.checkInitialConnection());
    _connectionSub = ConnectivityService.instance.onConnectivityChanged.listen((
      isOnline,
    ) {
      if (!mounted) return;
      final cameBack = isOnline && !_online;
      setState(() => _online = isOnline);
      if (cameBack && _itemRow == null) _loadItem();
    });
  }

  Future<void> _loadItem() async {
    if (mounted) setState(() => _loadingItem = true);
    try {
      final row = await context.read<TransactionData>().itemFor(tx);
      if (!mounted) return;
      setState(() => _itemRow = row);
    } catch (_) {
      // Offline / error -> show fallback in chips.
    } finally {
      if (mounted) setState(() => _loadingItem = false);
    }
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _qtyCtrl.dispose();
    unawaited(_connectionSub?.cancel());
    super.dispose();
  }

  bool get _hasChanges =>
      _locationCtrl.text.trim().toUpperCase() != tx.locationCode ||
      _qtyCtrl.text.trim() != tx.quantity.toString() ||
      _direction != tx.direction ||
      _type != _originalType;

  // ===================================================================
  // SAVE
  // ===================================================================
  Future<void> _save() async {
    if (!_online) return;
    if (!_hasChanges) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      _locationError = null;
    });
    if (!_formKey.currentState!.validate()) return;

    final newLocation = _locationCtrl.text.trim().toUpperCase();
    final newQty = int.parse(_qtyCtrl.text.trim());

    final provider = context.read<TransactionData>();

    setState(() => _isSaving = true);

    try {
      if (newLocation != tx.locationCode &&
          !await provider
              .locationExists(newLocation)
              .timeout(const Duration(seconds: 10))) {
        setState(() => _locationError = 'This location doesn\'t exist');
        return;
      }

      final updated = tx.copyWith(
        locationCode: newLocation,
        quantity: newQty,
        direction: _direction,
        type: _type!,
      );

      await provider
          .updateTransaction(original: tx, updated: updated)
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;
      _showMessage('Changes saved');
      Navigator.pop(context);
    } on InsufficientStockException catch (e) {
      _showMessage(
        _belowZeroMessage(
          e,
          'save: changing ${tx.direction} ${tx.quantity} '
          'to $_direction $newQty',
        ),
        isError: true,
      );
    } on TimeoutException {
      _showMessage('Couldn\'t save. Check your connection.', isError: true);
    } catch (_) {
      _showMessage('Couldn\'t save. Try again.', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ===================================================================
  // REVERSE (A4)
  // ===================================================================
  Future<bool> _confirmReverse() async {
    final stockNow = _itemRow?.quantity;
    final stockAfter = stockNow == null ? null : stockNow - tx.stockEffect;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ReverseDialog(
        transaction: tx,
        stockNow: stockNow,
        stockAfter: stockAfter,
      ),
    );
    return ok ?? false;
  }

  Future<void> _reverse() async {
    if (!_online) return;
    if (_hasChanges) {
      _showMessage('Save or cancel your changes before reversing.');
      return;
    }
    if (!await _confirmReverse()) return;
    if (!mounted) return;

    final provider = context.read<TransactionData>();
    // WHO is reversing: the id of the signed-in admin. It is saved on the
    // reversal and on the original, so the audit trail says WHICH admin did
    // it (before, it always saved the plain word 'Admin').
    // `?.` = "if currentUser is null, the result is null";
    // `??` = "and if it is null, use 'Admin' instead".
    final String adminId =
        context.read<StaffAuthService>().currentUser?.uid ?? 'Admin';
    setState(() => _isSaving = true);

    try {
      await provider
          .reverseTransaction(original: tx, reversedBy: adminId)
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      _showMessage('Transaction #${tx.transactionId} reversed');
      Navigator.pop(context);
    } on InsufficientStockException catch (e) {
      _showMessage(
        _belowZeroMessage(e, 'reverse: undoing ${tx.direction} ${tx.quantity}'),
        isError: true,
      );
    } on TimeoutException {
      _showMessage('Couldn\'t reverse. Check your connection.', isError: true);
    } catch (_) {
      _showMessage('Couldn\'t reverse. Try again.', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Clear text for "the stock would go below zero", e.g.
  /// "Can't save: changing IN 101 to OUT 101 would leave -69 pcs of
  ///  1BMBM010-1003 in stock (133 now)."
  String _belowZeroMessage(InsufficientStockException e, String action) {
    final now = e.available;
    final change = e.requested;
    if (now == null || change == null) return e.message; // old-style error
    final after = now - change;
    return "Can't $action would leave $after pcs of ${tx.itemCode} "
        'in stock ($now now).';
  }

  void _showMessage(String text, {bool isError = false}) {
    showAppSnackBar(context, text, isError: isError);
  }

  // ===================================================================
  // LEAVING WITH UNSAVED CHANGES
  // ===================================================================
  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your edits to this transaction will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _cancel() async {
    if (!_hasChanges || await _confirmDiscard()) {
      if (mounted) Navigator.pop(context);
    }
  }

  // ===================================================================
  // WHO LOGGED IT: turn the stored id into a real name
  // ===================================================================
  String _loggedByName(StaffProvider staff) {
    final id = tx.stockKeeperId.trim();
    if (id.isEmpty) return '—';

    // 1. A worker: look the id up in the staff list (it also holds
    //    deactivated workers, so old transactions keep their name).
    for (final m in staff.approved) {
      if (m.id == id) return m.fullName;
    }

    // 2. The signed-in admin (a reversal is logged under the admin's id).
    final me = context.read<StaffAuthService>().currentUser;
    if (me != null && me.uid == id) {
      final name = (me.displayName ?? '').trim();
      return name.isEmpty ? 'You' : name;
    }

    // 3. A Firebase id is long and has no spaces. Never show that to the
    //    user. While the staff list is still loading, show a dots placeholder.
    if (id.length >= 20 && !id.contains(' ')) {
      return staff.isLoading ? '…' : 'Unknown worker';
    }

    // 4. Older records saved a plain word ('Admin', 'StockKeeper'): show it.
    return id;
  }

  // ===================================================================
  // UI
  // ===================================================================
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // `watch` = rebuild when the staff list arrives, so "…" becomes the name.
    final staff = context.watch<StaffProvider>();
    final locked = tx.reversed || tx.isReversal;
    final readOnly = locked || _isSaving || !_online;

    return PopScope(
      canPop: !_hasChanges || locked,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          centerTitle: false,
          title: Text('Transaction #${tx.numericId}'),
          actions: [
            if (!locked)
              Padding(
                padding: const EdgeInsets.only(right: AppTheme.spaceMd),
                child: _ReverseButton(
                  onPressed: (_isSaving || !_online) ? null : _reverse,
                ),
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.spaceLg,
            AppTheme.spaceSm,
            AppTheme.spaceLg,
            AppTheme.spaceXl,
          ),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            onChanged: () => setState(() {}),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_online && !locked)
                  const OfflineBanner(
                    message: 'Connect to the internet to edit or reverse this transaction.',
                  ),
                if (tx.reversed) const _ReversedBanner(title: 'Reversed'),
                if (tx.isReversal)
                  _ReversedBanner(
                    title: 'Reversal of #${tx.reversalOf ?? '—'}',
                  ),
                _SummaryCard(transaction: tx),
                const SizedBox(height: AppTheme.spaceXl),

                // ============ SECTION 1: RECORD (read only) ============
                const _SectionTitle('Record · read only'),
                Row(
                  children: [
                    Expanded(
                      child: _ReadOnlyField(
                        icon: Icons.person_outline,
                        label: 'Logged by',
                        value: _loggedByName(staff),
                      ),
                    ),
                    const SizedBox(width: AppTheme.spaceSm),
                    Expanded(
                      child: _ReadOnlyField(
                        icon: Icons.calendar_today_outlined,
                        label: 'Date',
                        value: DateFormat('d MMM y, HH:mm')
                            .format(tx.timestamp.toLocal()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.spaceXl),

                // ============ SECTION 2: ITEM (read only) ============
                const _SectionTitle('Item · read only'),
                _ItemCard(
                  itemCode: tx.itemCode.isNotEmpty
                      ? tx.itemCode
                      : (_itemRow?.code ?? (_loadingItem ? '…' : '—')),
                  chips: _ItemInfoChips(
                    length: lengthText(_itemRow?.length ?? tx.length),
                    stock: _loadingItem
                        ? '…'
                        : (_itemRow == null
                              ? '—'
                              : '${_itemRow!.quantity} pcs'),
                    weight: _loadingItem
                        ? '…'
                        : (_itemRow == null
                              ? '—'
                              : '${NumberFormat('#,##0.#').format(_itemRow!.totalWeightKg)} kg'),
                  ),
                ),
                const SizedBox(height: AppTheme.spaceXl),

                // ============ SECTION 3: MOVEMENT (editable) ============
                _SectionTitle(
                  (locked || !_online) ? 'Movement' : 'Movement · editable',
                ),
                _SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DirectionSegmentedButton(
                        value: _direction,
                        onChanged: readOnly
                            ? null
                            : (newDirection) => setState(() {
                                _direction = newDirection;
                                _type = _direction == tx.direction
                                    ? _originalType
                                    : _resolveTypeLabel(null, _direction);
                              }),
                      ),
                      const SizedBox(height: AppTheme.spaceLg),

                      const _FieldLabel('Quantity'),
                      TextFormField(
                        controller: _qtyCtrl,
                        readOnly: readOnly,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.inventory_2_outlined),
                          suffixText: 'pcs',
                        ),
                        validator: (v) => validateTransactionQuantity(
                          v,
                          direction: _direction,
                          availableStock: _itemRow == null
                              ? null
                              : _itemRow!.quantity +
                                    (tx.direction == 'OUT' ? tx.quantity : 0),
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceLg),

                      TransactionTypeDropdown(
                        direction: _direction,
                        value: _type,
                        enabled: !readOnly,
                        label: 'Transaction type',
                        onChanged: (label) {
                          if (label != null) {
                            setState(() => _type = label);
                          }
                        },
                      ),
                      const SizedBox(height: AppTheme.spaceLg),

                      const _FieldLabel('Location'),
                      TextFormField(
                        controller: _locationCtrl,
                        readOnly: readOnly,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.location_on_outlined),
                          hintText: 'WH1-B3-02',
                          errorText: _locationError,
                        ),
                        validator: (v) {
                          final s = (v ?? '').trim().toUpperCase();
                          if (!RegExp(r'^WH\d+-[A-Z]\d+-\d{2}$').hasMatch(s)) {
                            return 'Format: WH1-B3-02';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),

                if (tx.editedAt != null) ...[
                  const SizedBox(height: AppTheme.spaceSm),
                  Text(
                    'Last edited · '
                    '${DateFormat('d MMM y, HH:mm').format(tx.editedAt!.toLocal())}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: locked
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.spaceLg,
                    AppTheme.spaceSm,
                    AppTheme.spaceLg,
                    AppTheme.spaceMd,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isSaving ? null : _cancel,
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: AppTheme.spaceMd),
                      Expanded(
                        child: !_online
                            ? FilledButton.icon(
                                onPressed: null,
                                icon: const Icon(Icons.wifi_off),
                                label: const Text('Offline'),
                              )
                            : FilledButton.icon(
                                onPressed: _isSaving ? null : _save,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: AppTheme.iconMd,
                                        height: AppTheme.iconMd,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          // dark: the Save button is bright green
                                          color: AppTheme.textColorPrimary,
                                        ),
                                      )
                                    : const Icon(Icons.check),
                                label: Text(
                                  _isSaving ? 'Saving…' : 'Save changes',
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

// =====================================================================
// Small private widgets (extracted to keep build() readable)
// =====================================================================

/// The big card at the top: the sign, the word and the BIG number.
///
/// AURORA look (the dark-green box is gone):
///   * IN  = a pale MINT card with a soft green glow, GREEN number;
///   * OUT = a pale ROSE card with a soft red glow, RED number;
///   * the IN/OUT sign is the shared `DirectionBadge` with a white fill, so
///     it stands out from the tinted card;
///   * the number keeps its + or − sign, so the colour is never the only clue.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.transaction});
  final TransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final isIn = t.direction == 'IN';
    final textTheme = Theme.of(context).textTheme;

    // Everything that changes between IN and OUT, picked once here.
    //   ink   = the number and the arrow
    //   deep  = the small word ("IN · STORE") and "pcs"
    //   fill  = the card's two gradient colours (light → a bit deeper)
    //   edge  = the card's thin outline
    final Color ink = isIn ? AppTheme.primaryColor : AppTheme.errorColor;
    final Color deep = isIn
        ? AppTheme.onSecondaryContainer
        : const Color(0xFF7A1414);
    final List<Color> fill = isIn
        ? const [Color(0xFFF1FBF7), AppTheme.green100]
        : const [Color(0xFFFFF6F6), Color(0xFFFAD9D9)];
    final Color edge = isIn ? AppTheme.green100 : const Color(0xFFF3C3C3);

    // `Semantics` = what the screen reader (TalkBack) says out loud.
    return Semantics(
      label:
          '${isIn ? 'In' : 'Out'}, ${isIn ? 'plus' : 'minus'} ${t.quantity} pieces',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          vertical: AppTheme.spaceXl,
          horizontal: AppTheme.spaceLg,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: fill,
          ),
          borderRadius: AppTheme.borderRadiusMd, // was borderRadiusLg
          border: Border.all(color: edge),
        ),
        child: Column(
          children: [
            DirectionBadge(
              direction: t.direction,
              size: AppTheme.badgeMd,
              filled: false, // white circle on the tinted card
            ),
            const SizedBox(height: AppTheme.spaceSm),
            Text(
              isIn ? 'IN · STORE' : 'OUT · WITHDRAW',
              style: textTheme.bodySmall?.copyWith(
                color: deep,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: AppTheme.spaceXs),
            // `Text.rich` = one line made of several differently styled parts.
            Text.rich(
              TextSpan(
                style: textTheme.displayLarge?.copyWith(color: ink),
                children: [
                  TextSpan(
                    text:
                        '${isIn ? '+' : '−'}'
                        '${NumberFormat.decimalPattern().format(t.quantity)}',
                  ),
                  TextSpan(
                    text: ' pcs',
                    style: textTheme.titleMedium?.copyWith(
                      color: deep,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One read-only fact (Logged by, Date): a white card with a thin line.
/// (The editable card below has real input fields, so the two differ.)
class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMd,
        vertical: AppTheme.spaceMd,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: AppTheme.iconMd, color: AppTheme.textColorSecondary),
          const SizedBox(width: AppTheme.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: textTheme.bodySmall),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge?.copyWith(
                    color: AppTheme.textColorPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceSm),
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

/// "Reversed" / "Reversal of #2" at the top of a locked transaction.
/// It used to be a YELLOW box. Yellow now means "Pending" only, so this is
/// the grey "Reversed" chip (outline + undo icon) of the shared StatusChip.
class _ReversedBanner extends StatelessWidget {
  const _ReversedBanner({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceMd),
      child: Row(
        children: [
          StatusChip(kind: StatusKind.reversed, label: title),
          const SizedBox(width: AppTheme.spaceSm),
          Text('Read only', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AppTheme.spaceXs,
        bottom: AppTheme.spaceSm,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// A white card with a thin border (the editable "Movement" section).
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: child,
    );
  }
}

/// The item card (read-only, so the same pale green as `_ReadOnlyField`).
class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.itemCode, required this.chips});
  final String itemCode;
  final Widget chips;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      decoration: BoxDecoration(
        color: AppTheme.secondaryContainer,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(color: AppTheme.green100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.qr_code_2, color: AppTheme.textColorSecondary),
              const SizedBox(width: AppTheme.spaceMd),
              Expanded(
                child: Text(
                  itemCode,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const Icon(
                Icons.lock_outline,
                size: AppTheme.iconMd,
                color: AppTheme.textColorSecondary,
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spaceMd),
          chips,
        ],
      ),
    );
  }
}

/// The "Reverse" button in the app bar. It had only an icon (a round undo
/// arrow), so people could not tell what it does. Now the WORD is there.
/// Brand green = an action (same as Save), never a status colour.
class _ReverseButton extends StatelessWidget {
  const _ReverseButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.undo, size: AppTheme.iconSm),
      label: const Text('Reverse'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.onSecondaryContainer,
        backgroundColor: AppTheme.secondaryContainer,
        side: const BorderSide(
          color: AppTheme.primaryColor,
          width: AppTheme.borderMedium,
        ),
        // The theme makes outlined buttons 48 high; 40 fits the app bar.
        minimumSize: const Size(0, AppTheme.controlHeight - AppTheme.spaceSm),
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMd),
      ),
    );
  }
}

class _ReverseDialog extends StatelessWidget {
  const _ReverseDialog({
    required this.transaction,
    required this.stockNow,
    required this.stockAfter,
  });

  final TransactionModel transaction;
  final int? stockNow;
  final int? stockAfter;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final textTheme = Theme.of(context).textTheme;
    final reversalIsIn = t.oppositeDirection == 'IN';
    // Green/red is used ONLY for the signed movement ("IN +20"), like
    // everywhere else. The two stock numbers are neutral.
    final moveColor = reversalIsIn
        ? AppTheme.successColor
        : AppTheme.errorColor;
    final notEnough = stockAfter != null && stockAfter! < 0;

    // No `shape:` here: the dialog takes its look from `dialogTheme`.
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.undo, color: AppTheme.primaryColor),
          const SizedBox(width: AppTheme.spaceSm),
          Expanded(child: Text('Reverse transaction #${t.numericId}')),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This undoes the movement by adding the opposite '
            'transaction. Nothing is deleted.',
            style: textTheme.bodyMedium,
          ),
          if (stockNow != null && stockAfter != null) ...[
            const SizedBox(height: AppTheme.spaceMd),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spaceMd,
                vertical: AppTheme.spaceMd,
              ),
              decoration: BoxDecoration(
                color: AppTheme.secondaryContainer,
                borderRadius: AppTheme.borderRadiusMd,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _StockNumber(label: 'Stock now', value: stockNow!),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${t.oppositeDirection} '
                        '${reversalIsIn ? '+' : '−'}${t.quantity}',
                        style: textTheme.labelLarge?.copyWith(color: moveColor),
                      ),
                      const SizedBox(width: AppTheme.spaceXs),
                      const Icon(
                        Icons.arrow_forward,
                        size: AppTheme.iconSm,
                        color: AppTheme.textColorSecondary,
                      ),
                    ],
                  ),
                  _StockNumber(
                    label: 'After',
                    value: stockAfter!,
                    color: notEnough ? AppTheme.errorColor : null,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTheme.spaceSm),
          Row(
            children: [
              Icon(
                notEnough ? Icons.error_outline : Icons.lock_outline,
                size: AppTheme.iconSm,
                color: notEnough
                    ? AppTheme.errorColor
                    : AppTheme.textColorSecondary,
              ),
              const SizedBox(width: AppTheme.spaceXs),
              Expanded(
                child: Text(
                  notEnough
                      ? 'Not enough stock to reverse this.'
                      : 'Transaction #${t.numericId} will be locked after this.',
                  style: textTheme.bodySmall?.copyWith(
                    color: notEnough
                        ? AppTheme.errorColor
                        : AppTheme.textColorSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spaceLg),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: AppTheme.spaceMd),
              Expanded(
                // No colour override: the theme's bright-green button with
                // dark text is the one that is readable.
                child: FilledButton.icon(
                  onPressed: notEnough
                      ? null
                      : () => Navigator.pop(context, true),
                  icon: const Icon(Icons.undo, size: AppTheme.iconMd),
                  label: const Text('Yes, reverse'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StockNumber extends StatelessWidget {
  const _StockNumber({required this.label, required this.value, this.color});

  final String label;
  final int value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(label, style: textTheme.bodySmall),
        Text(
          '$value',
          style: textTheme.titleLarge?.copyWith(
            color: color ?? AppTheme.textColorPrimary,
          ),
        ),
      ],
    );
  }
}

/// The three small boxes: Length · In stock · Total weight.
/// "In stock" is NEUTRAL now. It was green, but stock is not a gain (green
/// is only for a "+" number), and 375 pcs in green looked like an IN.
class _ItemInfoChips extends StatelessWidget {
  const _ItemInfoChips({
    required this.length,
    required this.stock,
    required this.weight,
  });

  final String length;
  final String stock;
  final String weight;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _InfoChip(label: 'Length', value: length),
        ),
        const SizedBox(width: AppTheme.spaceSm),
        Expanded(
          child: _InfoChip(label: 'In stock', value: stock),
        ),
        const SizedBox(width: AppTheme.spaceSm),
        Expanded(
          child: _InfoChip(label: 'Total weight', value: weight),
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceSm,
        vertical: AppTheme.spaceSm,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusSm,
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        children: [
          Text(label, style: textTheme.bodySmall),
          const SizedBox(height: AppTheme.spaceXs / 2),
          // FittedBox(scaleDown) = a long value shrinks instead of overflowing.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: textTheme.labelLarge?.copyWith(
                color: AppTheme.textColorPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
