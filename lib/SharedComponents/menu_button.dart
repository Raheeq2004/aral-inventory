import 'package:flutter/material.dart';

/// The burger button at the top right that opens the EndDrawerMenu.
/// Used by both the admin and the stock keeper app bars.
class MenuButton extends StatelessWidget {
  const MenuButton({
    super.key,
    this.badgeCount = 0,
    this.badgeColor,
    this.tooltip = 'Menu',
  });

  final int badgeCount;
  final Color? badgeColor;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => Scaffold.of(context).openEndDrawer(),
      icon: Badge(
        isLabelVisible: badgeCount > 0,
        backgroundColor: badgeColor,
        label: Text('$badgeCount'),
        child: const Icon(Icons.menu_rounded),
      ),
      tooltip: tooltip,
    );
  }
}
