import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// Yellow notice shown when the phone has no internet.
/// Yellow = "waiting / be careful", the same meaning as a Pending chip.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({
    super.key,
    required this.message,
    this.title = 'You\'re offline',
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: AppTheme.spaceMd),
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      decoration: BoxDecoration(
        color: AppTheme.warningContainer,
        border: Border.all(
          color: AppTheme.warningBorder,
          width: AppTheme.borderMedium,
        ),
        borderRadius: AppTheme.borderRadiusMd,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: AppTheme.iconMd,
            color: AppTheme.warningColor,
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.labelLarge?.copyWith(
                    color: AppTheme.textColorPrimary,
                  ),
                ),
                const SizedBox(height: AppTheme.spaceXs / 2),
                Text(
                  message,
                  style: text.bodyMedium?.copyWith(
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
