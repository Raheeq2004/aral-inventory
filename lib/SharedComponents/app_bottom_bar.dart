import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────
// THE BOTTOM BAR (the pages: Dashboard · Transactions · Reports · Staff)
//
// Design N2 ("floating dark-green bar"):
//   • the bar FLOATS a little above the bottom edge, rounded, in the dark
//     green of the brand;
//   • EVERY page shows its name under its icon (easier for the user than
//     guessing from icons alone);
//   • the page you are on = a bright green round "bubble" behind its icon
//     and a bold white name. The bubble GLIDES to the new page when you tap;
//   • the other pages = pale-green icon and name;
//   • a yellow bubble with a number = something waits for the admin
//     (same yellow as the "Pending" chip).
//
// WHY our own widget and not Flutter's NavigationBar?
//   NavigationBar cannot float, and cannot slide ONE bubble between pages.
//   The public API of this file is the same as before, so admin_routing.dart
//   does not change. The worker app can reuse it later.
// ─────────────────────────────────────────────────────────────────────────

/// One page of the bar. `const` = created once, never changes.
class AppBottomDestination {
  const AppBottomDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badgeCount = 0,
  });

  final IconData icon; //          the icon when you are NOT on this page
  final IconData selectedIcon; //  the icon when you ARE on this page
  final String label; //           the name ("Staff")

  /// A number in a yellow bubble on the icon. 0 = no bubble.
  final int badgeCount;
}

/// The bar itself. It keeps no state: the parent says which page is
/// selected ([selectedIndex]) and hears about taps ([onSelected]).
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<AppBottomDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Diameter of the green bubble: 24 (icon) + 12 air = 36.
  static const double _bubble = AppTheme.iconLg + AppTheme.spaceMd;

  /// Height of the bar: bubble + name + a little air = 68.
  static const double _barHeight =
      AppTheme.controlHeight + AppTheme.spaceLg + AppTheme.spaceXs;

  @override
  Widget build(BuildContext context) {
    // "Reduce motion" in the phone settings: then the bubble jumps instead
    // of gliding (Duration.zero = no animation).
    final bool still = MediaQuery.disableAnimationsOf(context);
    final Duration speed = still ? Duration.zero : AppTheme.durMedium;

    // SafeArea = keep clear of the phone's gesture bar at the bottom.
    return SafeArea(
      top: false,
      child: Padding(
        // The margin around the bar is what makes it "float". The page
        // background shows through it.
        padding: const EdgeInsets.fromLTRB(
          AppTheme.spaceMd,
          0,
          AppTheme.spaceMd,
          AppTheme.spaceSm,
        ),
        // Material = the bar's surface. AURORA: WHITE with a thin line and a
        // very soft shadow (it was dark green). `clipBehavior` cuts the
        // touch ripples at the rounded corners. `shape` + `elevation`
        // draw the line and the shadow; `shadowColor` keeps it gentle.
        child: Material(
          color: AppTheme.surfaceColor,
          elevation: 3,
          shadowColor: AppTheme.graphite900.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: AppTheme.borderRadiusMd, // was borderRadiusLg
            side: const BorderSide(color: AppTheme.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: _barHeight,
            // LayoutBuilder tells us how wide the bar is, so we can work
            // out where the bubble must sit under each page.
            child: LayoutBuilder(
              builder: (context, box) {
                final double slot = box.maxWidth / destinations.length;
                return Stack(
                  children: [
                    // The ONE green bubble. AnimatedPositioned = when `left`
                    // changes, it slides to the new place instead of jumping.
                    AnimatedPositioned(
                      duration: speed,
                      curve: AppTheme.easeMove,
                      left: slot * selectedIndex + (slot - _bubble) / 2,
                      top: AppTheme.spaceSm,
                      width: _bubble,
                      height: _bubble,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppTheme.accentColor,
                          borderRadius: AppTheme.borderRadiusMd, // use borderRadiusSm for the small 24-px ones
                        ),
                      ),
                    ),
                    // The pages, side by side. `Expanded` = equal width each.
                    Row(
                      children: [
                        for (int i = 0; i < destinations.length; i++)
                          Expanded(
                            child: _BottomItem(
                              destination: destinations[i],
                              selected: i == selectedIndex,
                              speed: speed,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.destination,
    required this.selected,
    required this.speed,
    required this.onTap,
  });

  final AppBottomDestination destination;
  final bool selected;
  final Duration speed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // On the green bubble: dark icon. On the white bar: grey icon.
    final Color iconInk = selected
        ? AppTheme.textColorPrimary
        : AppTheme.textColorSecondary;

    // The icon, with the yellow bubble on top when something waits.
    // TweenAnimationBuilder fades the icon colour from the old value to the
    // new one, so it changes together with the gliding bubble.
    final Widget icon = TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: iconInk),
      duration: speed,
      builder: (context, color, child) => Badge(
        isLabelVisible: destination.badgeCount > 0,
        backgroundColor: AppTheme.warningBorder,
        textColor: AppTheme.textColorPrimary,
        label: Text('${destination.badgeCount}'),
        child: Icon(
          selected ? destination.selectedIcon : destination.icon,
          size: AppTheme.iconLg,
          color: color,
        ),
      ),
    );

    // `Semantics` = what TalkBack says: "Staff, tab, selected".
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(top: AppTheme.spaceSm),
          child: Column(
            children: [
              // The icon sits in a box as big as the bubble, so it is
              // exactly in the middle of the bubble.
              SizedBox(
                height: AppBottomBar._bubble,
                child: Center(child: icon),
              ),
              const SizedBox(height: AppTheme.spaceXs / 2),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spaceXs,
                ),
                // FittedBox(scaleDown) = if the name is too wide (a small
                // phone or a big system font), it shrinks a little instead of
                // being cut off. "Transactions" is the longest name.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedDefaultTextStyle(
                    duration: speed,
                    style: Theme.of(context).textTheme.labelMedium!.copyWith(
                      color: selected
                          ? AppTheme.textColorPrimary
                          : AppTheme.textColorSecondary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    child: Text(destination.label, maxLines: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
