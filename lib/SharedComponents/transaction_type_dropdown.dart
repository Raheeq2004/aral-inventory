import 'package:aral_project/Admin/Models/transaction_types.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

class TransactionTypeDropdown extends StatelessWidget {
  const TransactionTypeDropdown({
    super.key,
    required this.direction,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.label = 'Transaction type',
  });

  final String direction; // 'IN' or 'OUT'
  final String?
  value; // Arabic label (or legacy code/label normalized via typeByCode)
  final ValueChanged<String?>? onChanged;
  final bool enabled;
  final String label;

  String _resolveLabelValue(List<TransactionType> activeTypes) {
    final raw = (value ?? '').trim();
    if (raw.isNotEmpty) {
      // If an existing value is a code (e.g. 'sales_delivery' or 'reversal'), map to its Arabic label.
      final byCode = typeByCode(raw);
      if (byCode != null) return byCode.label;

      // If it already matches an active or retired Arabic label, keep it.
      for (final t in [...activeTypes, ...kRetiredTypes, kReversalType]) {
        if (t.label == raw) return t.label;
      }
    }
    return typeByCode(defaultTypeFor(direction))!.label;
  }

  @override
  Widget build(BuildContext context) {
    final activeTypes = typesFor(direction);
    final resolvedValue = _resolveLabelValue(activeTypes);
    final isReversalLabel = resolvedValue == kReversalType.label;

    final items = <TransactionType>[
      ...activeTypes,
      if (isReversalLabel) kReversalType,
      if (!isReversalLabel &&
          kRetiredTypes.any((t) => t.label == resolvedValue))
        kRetiredTypes.firstWhere((t) => t.label == resolvedValue),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The label uses the theme's "label" style (14 w600) instead of a
        // hand-typed 15 w700, like every other field label in the app.
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: AppTheme.spaceSm),
        DropdownButtonFormField<String>(
          key: ValueKey('tx-type-$direction'),
          initialValue: resolvedValue,
          isExpanded: true,
          validator: (v) =>
              (v == null || v.isEmpty) ? 'Choose a type for $direction' : null,
          // No borders / fill here: the theme's inputDecorationTheme already
          // gives white fill, grey border, 8 px corners and a green focus
          // line, so this field now matches every other field.
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.category_outlined),
          ),
          items: items
              .map(
                (t) => DropdownMenuItem<String>(
                  value: t.label,
                  child: Align(
                    alignment: Alignment.centerRight,
                    // value stays the plain Arabic label (what we save);
                    // the text shown adds the shortcut: «مبيعات · DOP».
                    child: Text(t.display, textDirection: TextDirection.rtl),
                  ),
                ),
              )
              .toList(),
          onChanged: (!enabled || isReversalLabel) ? null : onChanged,
        ),
      ],
    );
  }
}