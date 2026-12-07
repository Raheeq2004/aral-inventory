import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The small "+10 / +50 / +100 / +150" chips under the quantity field.
///
/// White, grey outline, DARK text (it was green text before: green is
/// kept for the main button only). A compact 32 px high pill — the big
/// 48 px height of the normal buttons would make four of them too heavy.
class QuickAddButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap; // null = disabled (while submitting)

  const QuickAddButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.textColorPrimary,
        backgroundColor: AppTheme.surfaceColor,
        side: const BorderSide(
          color: AppTheme.greyColor,
          width: AppTheme.borderMedium,
        ),
        shape: const StadiumBorder(),
        // The theme gives every outlined button a 48 px minimum height;
        // here we ask for a smaller one on purpose.
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMd),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: Theme.of(context).textTheme.labelLarge,
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }
}
