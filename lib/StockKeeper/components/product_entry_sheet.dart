import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/StockKeeper/providers/scan_flow_provider.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// =====================================================================
// "Can't scan? Enter code manually" — PRODUCT version (Step 1).
//
// While the keeper types an item code, the matching items appear right
// under the field (from the copy saved on the phone → instant, offline
// too). An optional LENGTH field filters that list. The keeper TAPS the
// right row → that exact item (its ITM id) is used. No second pop-up,
// no typing mistakes ("6" vs "6.0"), and real duplicates (same code AND
// same length) can be told apart by finish / SW / stock / ITM number.
//
// The LOCATION version (Step 2) is still showManualCodeSheet.
// =====================================================================

/// What the sheet returns. Exactly ONE of the two is set:
///   [picked] → the keeper tapped a row in the list (an exact item)
///   [typed]  → the keeper pressed Confirm with the text they typed
///              (an id like "1201", or a code with no list to tap)
class ProductEntryResult {
  const ProductEntryResult.picked(ItemRow this.picked) : typed = null;
  const ProductEntryResult.typed(String this.typed) : picked = null;

  final ItemRow? picked;
  final String? typed;
}

/// Opens the sheet. [matchesFor] gives all rows of an item code (Step 1
/// passes OfflineCatalog.byCode). [catalogReady] = false → the phone has
/// no saved copy yet, so we can't list matches (Confirm still searches).
///
/// Returns null on Cancel.
Future<ProductEntryResult?> showProductEntrySheet(
  BuildContext context, {
  required List<ItemRow> Function(String code) matchesFor,
  required bool catalogReady,
}) {
  return showModalBottomSheet<ProductEntryResult>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true, // moves up with the keyboard, can be tall
    builder: (_) =>
        _ProductEntrySheet(matchesFor: matchesFor, catalogReady: catalogReady),
  );
}

class _ProductEntrySheet extends StatefulWidget {
  const _ProductEntrySheet({
    required this.matchesFor,
    required this.catalogReady,
  });

  final List<ItemRow> Function(String code) matchesFor;
  final bool catalogReady;

  @override
  State<_ProductEntrySheet> createState() => _ProductEntrySheetState();
}

class _ProductEntrySheetState extends State<_ProductEntrySheet> {
  final _codeCtrl = TextEditingController();
  final _lengthCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _lengthCtrl.dispose();
    super.dispose();
  }

  String get _code => _codeCtrl.text.trim().toUpperCase();

  /// The typed length as a number, or null if empty / not a number.
  /// Accepts "6", "6.0", "6,3" (comma) and "6 m" (letters removed).
  double? get _length {
    final cleaned = _lengthCtrl.text
        .replaceAll(',', '.') // some keyboards type a comma
        .replaceAll(RegExp(r'[^0-9.]'), ''); // keep digits and the dot
    return double.tryParse(cleaned);
  }

  /// true when the text is an item NUMBER ("1201" / "ITM-1201"):
  /// then there's no list — Confirm opens that exact item.
  bool get _isIdText =>
      ScanFlowProvider.productIdFrom(_code, allowBareNumber: true) != null;

  /// Rows to show: all rows of the code, filtered by the length (if any),
  /// sorted by length then by id (so the order never jumps around).
  List<ItemRow> get _matches {
    if (_code.length < 3 || _isIdText) return const <ItemRow>[];
    var rows = widget.matchesFor(_code);
    final len = _length;
    if (len != null) {
      // (a - b).abs() < 0.001 → "equal" for decimals (6.3 is not stored
      // exactly in binary, so == could fail).
      rows = rows.where((r) => (r.length - len).abs() < 0.001).toList();
    }
    return [...rows]..sort((a, b) {
      final byLength = a.length.compareTo(b.length);
      return byLength != 0 ? byLength : (a.id ?? 0).compareTo(b.id ?? 0);
    });
  }

  /// true if 2+ rows in [rows] have the SAME length (real duplicates).
  bool _hasSameLength(List<ItemRow> rows) {
    final seen = <String>{};
    for (final r in rows) {
      // a Set's add() returns false if the value was already there
      if (!seen.add(r.length.toStringAsFixed(3))) return true;
    }
    return false;
  }

  void _confirm() {
    if (_code.isEmpty) {
      setState(() => _error = 'Enter a number or a code');
      return;
    }
    Navigator.pop(context, ProductEntryResult.typed(_code));
  }

  void _pick(ItemRow row) =>
      Navigator.pop(context, ProductEntryResult.picked(row));

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.of(context).viewInsets.bottom;
    final matches = _matches;
    final allOfCode = (_code.length >= 3 && !_isIdText)
        ? widget.matchesFor(_code)
        : const <ItemRow>[];
    // the code exists but the length filter removed everything
    final filteredOut = allOfCode.isNotEmpty && matches.isEmpty;
    // looks like a real code, we have the phone copy, and nothing matches
    final noSuchCode =
        widget.catalogReady &&
        allOfCode.isEmpty &&
        ScanFlowProvider.looksLikeItemCode(_code);

    // The list may be at most 30% of the screen height (instead of a fixed
    // 240 px): on a small phone with the keyboard open there's little room.
    final listMaxHeight = MediaQuery.sizeOf(context).height * 0.3;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + keyboard),
        // SingleChildScrollView: if everything doesn't fit above the
        // keyboard, the sheet SCROLLS instead of overflowing (that was the
        // yellow-black "BOTTOM OVERFLOWED BY 113 PIXELS" warning).
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter product',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Type the number under the QR label (ITM-1201 or just 1201), '
                'or the item code.',
                style: TextStyle(color: AppTheme.textColorSecondary),
              ),
              const SizedBox(height: 14),

              // ---- 1) number or code ----
              const Text(
                'Item number or code',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _codeCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next, // "Next" → length field
                // every key press → rebuild → the list updates live
                onChanged: (_) => setState(() => _error = null),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.qr_code_2),
                  hintText: 'ITM-1201 or 2MFMF-BT128',
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 10),

              // ---- 2) optional length (filters the list) ----
              const Text(
                'Length (optional · filters the list)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _lengthCtrl,
                enabled: !_isIdText, // an id already means ONE exact item
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _confirm(),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.straighten),
                  hintText: '6',
                  suffixText: 'm',
                ),
              ),

              // ---- 3) what we found ----
              if (_isIdText)
                const _Hint(
                  icon: Icons.touch_app_outlined,
                  text: 'Press Confirm to open this exact item.',
                )
              else if (matches.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '${matches.length} '
                      '${matches.length == 1 ? 'item' : 'items'}'
                      '${_length != null ? ' · ${lengthText(_length!)}' : ' with this code'}',
                      style: const TextStyle(
                        color: AppTheme.textColorSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'Tap one',
                      style: TextStyle(
                        color: AppTheme.textColorSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // ConstrainedBox + ListView: at most 30% of the screen tall,
                // scrolls inside if there are more rows.
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: listMaxHeight),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceColor,
                      border: Border.all(color: AppTheme.borderColor),
                      borderRadius: AppTheme.borderRadiusMd,
                    ),
                    child: ListView.separated(
                      shrinkWrap: true, // only as tall as its rows
                      padding: EdgeInsets.zero,
                      itemCount: matches.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: AppTheme.borderColor),
                      itemBuilder: (_, i) => _MatchRow(
                        row: matches[i],
                        onTap: () => _pick(matches[i]),
                      ),
                    ),
                  ),
                ),
                if (_hasSameLength(matches))
                  const _Hint(
                    icon: Icons.warning_amber_rounded,
                    warning: true,
                    text:
                        'Same code and length. Check the finish or the ITM '
                        'number on the label.',
                  ),
              ] else if (filteredOut)
                _Hint(
                  icon: Icons.filter_alt_off_outlined,
                  text:
                      'No ${lengthText(_length ?? 0)} item with this code. '
                      'Clear the length to see all ${allOfCode.length}.',
                )
              else if (noSuchCode)
                const _Hint(
                  icon: Icons.search_off,
                  text:
                      'No item with this code. Check the label or ask your '
                      'admin.',
                )
              else if (!widget.catalogReady && _code.length >= 3)
                const _Hint(
                  icon: Icons.info_outline,
                  text: 'Press Confirm to search for this code.',
                ),

              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _confirm,
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Confirm'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of the match list: big length chip + ITM · finish + SW · stock.
class _MatchRow extends StatelessWidget {
  const _MatchRow({required this.row, required this.onTap});

  final ItemRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final id = row.id;
    final top = [
      if (id != null) productLabel(id),
      if (row.color.isNotEmpty) row.color,
    ].join(' · ');
    final bottom = [
      if (row.sw > 0) 'SW ${row.sw}',
      '${row.quantity} in stock',
    ].join(' · ');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: const BoxDecoration(
                color: AppTheme.primaryContainer,
                borderRadius: AppTheme.borderRadiusSm,
              ),
              child: Text(
                lengthText(row.length),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    top.isEmpty ? row.code : top,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    bottom,
                    style: const TextStyle(
                      color: AppTheme.textColorSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppTheme.borderColor),
          ],
        ),
      ),
    );
  }
}

/// A small icon + text line under the fields (grey, or amber if [warning]).
class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text, this.warning = false});

  final IconData icon;
  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final color = warning ? AppTheme.warningColor : AppTheme.textColorSecondary;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: warning
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
          : EdgeInsets.zero,
      decoration: warning
          ? BoxDecoration(
              color: AppTheme.warningContainer,
              border: Border.all(color: AppTheme.warningBorder),
              borderRadius: AppTheme.borderRadiusSm,
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
