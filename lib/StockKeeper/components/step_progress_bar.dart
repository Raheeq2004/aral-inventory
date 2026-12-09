import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The 3 steps of a stock movement: Product · Location · Quantity.
///
/// Same look as the stepper of the Import page, so the whole app agrees:
///   done    → light-green circle with a ✓
///   current → SOLID dark-green circle with its number
///   later   → white circle with a grey ring
class StepProgressBar extends StatelessWidget {
  final int currentStep; // 1 = Product, 2 = Location, 3 = Quantity

  const StepProgressBar({super.key, required this.currentStep});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _buildStepItem(context, stepNumber: 1, title: 'Product'),
        _buildConnectorLine(isActive: currentStep > 1),
        _buildStepItem(context, stepNumber: 2, title: 'Location'),
        _buildConnectorLine(isActive: currentStep > 2),
        _buildStepItem(context, stepNumber: 3, title: 'Quantity'),
      ],
    );
  }

  Widget _buildStepItem(
    BuildContext context, {
    required int stepNumber,
    required String title,
  }) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool isCompleted = stepNumber < currentStep;
    final bool isCurrent = stepNumber == currentStep;

    // The three looks of the circle, picked once.
    final Color fill = isCurrent
        ? AppTheme.primaryColor
        : isCompleted
        ? AppTheme.secondaryContainer
        : AppTheme.surfaceColor;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: AppTheme.iconLg,
          height: AppTheme.iconLg,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppTheme
                .borderRadiusMd, // use borderRadiusSm for the small 24-px ones
            // a grey ring only for the steps still to come
            border: (isCompleted || isCurrent)
                ? null
                : Border.all(
                    color: AppTheme.graphite300,
                    width: AppTheme.borderMedium,
                  ),
          ),
          child: isCompleted
              ? const Icon(
                  Icons.check_rounded,
                  size: AppTheme.iconSm,
                  color: AppTheme.onSecondaryContainer,
                )
              : Text(
                  '$stepNumber',
                  style: text.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isCurrent
                        ? Colors.white
                        : AppTheme.textColorSecondary,
                  ),
                ),
        ),
        const SizedBox(width: AppTheme.spaceSm),
        Text(
          title,
          style: text.labelLarge?.copyWith(
            color: isCurrent
                ? AppTheme.textColorPrimary
                : AppTheme.textColorSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildConnectorLine({required bool isActive}) {
    return Expanded(
      child: Container(
        height: AppTheme.borderThick,
        margin: const EdgeInsets.symmetric(horizontal: AppTheme.spaceSm),
        color: isActive ? AppTheme.primaryColor : AppTheme.borderColor,
      ),
    );
  }
}
