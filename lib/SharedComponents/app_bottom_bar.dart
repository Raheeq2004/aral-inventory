import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────
// THE BOTTOM BAR (the pages: Dashboard · Transactions · Reports · Staff)
//
// Design (agreed on the dashboard mockup):
//   • the page you are on = a DARK pill with its icon AND its name;
//   • the other pages = just a grey icon (more room, less noise);
//   • a yellow bubble with a number = something waits for the admin
//     (same yellow as the "Pending" chip).
//
// WHY our own widget and not Flutter's NavigationBar?
//   NavigationBar always shows a label under EVERY icon and puts the pill
//   BEHIND the icon only. Our design wants the name INSIDE the pill and only
//   for the selected page. This widget does that, and the worker app can
//   reuse it later.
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

  @override
  Widget build(BuildContext context) {
    // Material gives the bar a surface (colour) for the ripples to paint on.
    return Material(
      color: AppTheme.surfaceColor,
      // A thin line separates the bar from the page (no shadow).
      shape: const Border(top: BorderSide(color: AppTheme.borderColor)),
      // SafeArea = keep clear of the phone's gesture bar at the bottom.
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceMd,
            vertical: AppTheme.spaceSm,
          ),
          child: Row(
            // spaceAround = equal air around each item, whatever their width.
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (int i = 0; i < destinations.length; i++)
                _BottomItem(
                  destination: destinations[i],
                  selected: i == selectedIndex,
                  onTap: () => onSelected(i),
                ),
            ],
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
    required this.onTap,
  });

  final AppBottomDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool still = MediaQuery.disableAnimationsOf(context);
    final Duration speed = still ? Duration.zero : AppTheme.durBase;

    final Color ink = selected
        ? AppTheme.surfaceColor
        : AppTheme.textColorSecondary;

    // The icon, with the yellow bubble on top when something waits.
    final Widget icon = Badge(
      isLabelVisible: destination.badgeCount > 0,
      backgroundColor: AppTheme.warningBorder,
      textColor: AppTheme.textColorPrimary,
      label: Text('${destination.badgeCount}'),
      child: Icon(
        selected ? destination.selectedIcon : destination.icon,
        size: AppTheme.iconLg,
        color: ink,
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
        borderRadius: AppTheme.borderRadiusFull,
        // AnimatedContainer = when `decoration` or `padding` change, it glides
        // to the new value instead of jumping.
        child: AnimatedContainer(
          duration: speed,
          curve: AppTheme.easeMove,
          // 12 + 24 + 12 = 48 px tall: the minimum comfortable touch size.
          padding: EdgeInsets.symmetric(
            horizontal: selected ? AppTheme.spaceLg : AppTheme.spaceMd,
            vertical: AppTheme.spaceMd,
          ),
          decoration: BoxDecoration(
            color: selected ? AppTheme.textColorPrimary : Colors.transparent,
            borderRadius: AppTheme.borderRadiusFull,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              // AnimatedSize = the pill grows/shrinks smoothly when the name
              // appears or disappears.
              AnimatedSize(
                duration: speed,
                curve: AppTheme.easeMove,
                alignment: Alignment.centerLeft,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(left: AppTheme.spaceSm),
                        child: Text(
                          destination.label,
                          maxLines: 1,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: AppTheme.surfaceColor),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}