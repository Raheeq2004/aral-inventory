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

  // The saved text «Arabic · SHORT» (e.g. «خدمات · SRV»). Older values (only
  // the Arabic name, or a code) are understood too and shown the new way.
  final String? value;
  final ValueChanged<String?>? onChanged;
  final bool enabled;
  final String label;

  @override
  Widget build(BuildContext context) {
    final activeTypes = typesFor(direction);

    // Whatever is stored → the ONE type it means for this direction.
    // `!` = "I am sure it is not null": normalizeType always returns a code
    // that exists in the lists (it falls back to the default type).
    final current = typeByCode(normalizeType(value, direction))!;
    final resolvedValue = current.display;
    final isReversal = current.code == kReversalType.code;

    // The dropdown lists the active types. An old (retired) type or the
    // reversal is added ONLY when this row already has it, so it can be
    // shown; it is never offered for a new choice.
    final items = <TransactionType>[
      ...activeTypes,
      if (!activeTypes.any((t) => t.code == current.code)) current,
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
                  // value = display text = what is SAVED and what is shown:
                  // «مبيعات · DOP» (Arabic, a dot, the English shortcut).
                  value: t.display,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(t.display, textDirection: TextDirection.rtl),
                  ),
                ),
              )
              .toList(),
          onChanged: (!enabled || isReversal) ? null : onChanged,
        ),
      ],
    );
  }
}