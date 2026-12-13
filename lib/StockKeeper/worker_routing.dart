import 'package:aral_project/SharedComponents/end_drawer_menu.dart';
import 'package:aral_project/SharedComponents/menu_button.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_badge.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// A route for a page that lives INSIDE the worker shell ([WorkerRouting]).
/// [title] is what the shell's app bar shows while this page is on top.
/// Push it with the page's own context: `Navigator.push(context, ...)`.
Route<T> workerPageRoute<T>({
  required String title,
  required Widget page,
  String? name,
}) {
  return MaterialPageRoute<T>(
    settings: RouteSettings(name: name, arguments: title),
    builder: (_) => page,
  );
}

/// The worker app's shell. It is built ONCE: app bar (title, connectivity
/// chip, shared menu button) + the shared end drawer. The screens ([child]
/// first, then every page pushed with [workerPageRoute]) are routed in an
/// inner Navigator below the bar, so the bar and drawer never repeat or
/// reload; only the body changes and the title follows the page on top.
class WorkerRouting extends StatefulWidget {
  const WorkerRouting({super.key, required this.title, required this.child});

  /// Title while [child] is on top.
  final String title;

  /// The first screen of this shell.
  final Widget child;

  /// The shell above [context], or null when there is none.
  static WorkerRoutingState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<WorkerRoutingState>();

  @override
  State<WorkerRouting> createState() => WorkerRoutingState();
}

class WorkerRoutingState extends State<WorkerRouting> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final _PageTracker _pages = _PageTracker(_onPagesChanged);

  /// The inner Navigator: push new worker pages here.
  NavigatorState get navigator => _navigatorKey.currentState!;

  /// Route name of the page on top (null = unnamed).
  String? get currentRouteName =>
      _pages.stack.isEmpty ? null : _pages.stack.last.settings.name;

  String get _title {
    if (_pages.stack.isEmpty) return widget.title;
    final title = _pages.stack.last.settings.arguments;
    return title is String ? title : widget.title;
  }

  /// The tracker runs while the Navigator is being built or pushed, and
  /// setState is not allowed then: rebuild right after the frame instead.
  void _onPagesChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _popPage() => _navigatorKey.currentState?.maybePop();

  @override
  Widget build(BuildContext context) {
    // watch → this bar rebuilds when the pending list changes.
    final pending = context.watch<PendingSyncProvider>();
    final failed = pending.failedCount;
    final waiting = pending.waitingCount;
    // Failed is more urgent than waiting → show the failed number in red;
    // otherwise the waiting number in amber; nothing → no badge.
    final badgeCount = failed > 0 ? failed : waiting;

    final canPopPage = _pages.stack.length > 1;

    return PopScope(
      // Phone back button: while a page is open, close THAT page (not the
      // whole shell). On the first page it leaves, as before.
      canPop: !canPopPage,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final scaffold = _scaffoldKey.currentState;
        if (scaffold != null && scaffold.isEndDrawerOpen) {
          scaffold.closeEndDrawer();
          return;
        }
        _popPage();
      },
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          centerTitle: false,
          automaticallyImplyLeading: false,
          leading: canPopPage ? BackButton(onPressed: _popPage) : null,
          title: Text(_title),
          actions: [
            const ConnectivityBadge(),
            const SizedBox(width: AppTheme.spaceSm),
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
        endDrawer: const EndDrawerMenu(),
        body: Navigator(
          key: _navigatorKey,
          observers: [_pages],
          onGenerateRoute: (_) =>
              workerPageRoute<dynamic>(title: widget.title, page: widget.child),
        ),
      ),
    );
  }
}

/// Keeps the list of pages open in the inner Navigator (first → top).
/// Pop-ups, menus and dialogs are not [PageRoute]s, so they are ignored.
class _PageTracker extends NavigatorObserver {
  _PageTracker(this._onChanged);

  final VoidCallback _onChanged;
  final List<PageRoute<dynamic>> stack = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) {
      stack.add(route);
      _onChanged();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (stack.remove(route)) _onChanged();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (stack.remove(route)) _onChanged();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    // List.indexOf only accepts a PageRoute (unlike remove), so check first.
    final i = oldRoute is PageRoute ? stack.indexOf(oldRoute) : -1;
    if (i >= 0) {
      if (newRoute is PageRoute) {
        stack[i] = newRoute;
      } else {
        stack.removeAt(i);
      }
    } else if (newRoute is PageRoute) {
      stack.add(newRoute);
    }
    _onChanged();
  }
}
