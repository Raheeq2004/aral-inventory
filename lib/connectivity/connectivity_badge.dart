import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

import 'connectivity_service.dart';

/// The Online / Offline badge in the app bars.
///
/// Fix 3.9: no own copy of the state and no own subscription any more.
/// It just watches the ONE value ConnectivityService already keeps
/// (`isOnline`, started once in main.dart) and redraws when it changes.
class ConnectivityBadge extends StatelessWidget {
  const ConnectivityBadge({super.key});

  @override
  Widget build(BuildContext context) {
    // ValueListenableBuilder = rebuilds only this badge when isOnline changes.
    return ValueListenableBuilder<bool>(
      valueListenable: ConnectivityService.instance.isOnline,
      builder: (context, online, _) => _buildBadge(context, online),
    );
  }

  Widget _buildBadge(BuildContext context, bool online) {
    // The same badge for both states, only the colour, icon and word change:
    //   Online  → GREEN outline + soft green fill + cloud-done icon
    //   Offline → RED outline   + soft red fill   + cloud-off icon
    // Same border width, same padding (as StatusChip) → it keeps its size.
    // (Colour is never the only clue: the word and the icon change too.)
    final Color ink = online ? AppTheme.successColor : AppTheme.errorColor;
    final Color fill = online
        ? AppTheme.successContainer
        : AppTheme.errorContainer;

    // `disableAnimationsOf` = true when the phone's "reduce motion" is on.
    final Duration fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppTheme.durBase;

    return Semantics(
      label: online ? 'Online' : 'Offline',
      excludeSemantics: true,
      // AnimatedContainer = glides between the green and red outline.
      child: AnimatedContainer(
        duration: fade,
        curve: AppTheme.easeEnter,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceMd,
          vertical: AppTheme.spaceXs + 1,
        ),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: AppTheme.borderRadiusSm,
          border: Border.all(color: ink, width: AppTheme.borderMedium),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // AnimatedSwitcher = the old icon fades out, the new one fades in.
            // The ValueKey tells it the icon really changed.
            AnimatedSwitcher(
              duration: fade,
              child: Icon(
                online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                key: ValueKey(online),
                size: AppTheme.iconSm,
                color: ink,
              ),
            ),
            const SizedBox(width: AppTheme.spaceSm),
            Text(
              online ? 'Online' : 'Offline',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: AppTheme.textColorPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
