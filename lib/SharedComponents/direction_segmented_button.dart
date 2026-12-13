import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The IN · Store / OUT · Withdraw switch.
///
/// AURORA: the selected side is tinted with the colour of its direction:
/// IN = soft green with green text, OUT = soft red with red text. The other
/// side is white with grey text. The arrows (down = IN, up = OUT) match the
/// DirectionBadge, so the whole app speaks one visual language.
class DirectionSegmentedButton extends StatelessWidget {
  final String value; // 'IN' or 'OUT'
  final ValueChanged<String>? onChanged; // null disables the control

  const DirectionSegmentedButton({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    // The colour of the side that is selected right now.
    final bool isIn = value == 'IN';
    final Color ink = isIn ? AppTheme.successColor : AppTheme.errorColor;
    final Color soft = isIn
        ? AppTheme.successContainer
        : AppTheme.errorContainer;

    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<String>(
        // We already draw our own arrow icons, so hide Material's tick mark.
        showSelectedIcon: false,
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(
            const Size.fromHeight(AppTheme.controlHeight),
          ),
          shape: WidgetStateProperty.all(
            const RoundedRectangleBorder(borderRadius: AppTheme.borderRadiusSm),
          ),
          // resolveWith = pick a value depending on the state (selected?).
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? soft
                : AppTheme.surfaceColor;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? ink
                : AppTheme.textColorSecondary;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? BorderSide(color: ink, width: AppTheme.borderMedium)
                : const BorderSide(color: AppTheme.outlineColor);
          }),
          textStyle: WidgetStateProperty.all(
            Theme.of(context).textTheme.labelLarge,
          ),
        ),
        segments: const [
          ButtonSegment(
            value: 'IN',
            icon: Icon(Icons.arrow_downward_rounded, size: AppTheme.iconMd),
            label: Text('IN · Store'),
          ),
          ButtonSegment(
            value: 'OUT',
            icon: Icon(Icons.arrow_upward_rounded, size: AppTheme.iconMd),
            label: Text('OUT · Withdraw'),
          ),
        ],
        selected: {value},
        onSelectionChanged: onChanged == null
            ? null
            : (selection) => onChanged!(selection.first),
      ),
    );
  }
}
