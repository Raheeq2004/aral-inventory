import 'package:aral_project/SharedComponents/end_drawer_menu.dart';
import 'package:aral_project/SharedComponents/menu_button.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_badge.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class WorkerRouting extends StatefulWidget {
  final String title;
  final Widget child;
  const WorkerRouting({super.key, required this.title, required this.child});

  @override
  State<WorkerRouting> createState() => _WorkerRoutingState();
}

class _WorkerRoutingState extends State<WorkerRouting> {
  @override
  Widget build(BuildContext context) {
    // watch → this bar rebuilds when the pending list changes.
    final pending = context.watch<PendingSyncProvider>();
    final failed = pending.failedCount;
    final waiting = pending.waitingCount;
    // Failed is more urgent than waiting → show the failed number in red;
    // otherwise the waiting number in amber; nothing → no badge.
    final badgeCount = failed > 0 ? failed : waiting;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text(widget.title),
        actions: [
          const ConnectivityBadge(),
          const SizedBox(width: AppTheme.spaceSm),
          // The round letter replaces the burger icon: it opens the same side
          // menu (Import items · Change password · Log out).
          MenuButton(
            badgeCount: badgeCount,
            badgeColor: failed > 0
                ? AppTheme.errorColor
                : AppTheme.warningColor,
            tooltip: failed > 0
                ? '$failed could not sync'
                : waiting > 0
                ? '$waiting waiting to sync'
                : 'Menu',
          ),
          const SizedBox(width: AppTheme.spaceMd),
        ],
      ),
      endDrawer: EndDrawerMenu(),

      body: widget.child,
    );
  }
}
