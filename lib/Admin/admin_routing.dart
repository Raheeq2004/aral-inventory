import 'package:aral_project/Admin/DashboardPage/admin_dashboard.dart';
import 'package:aral_project/Admin/ImportPage/import_items_page.dart';
import 'package:aral_project/Admin/ReportsPage/reports_page.dart';
import 'package:aral_project/Admin/StaffPage/staff_page.dart';
import 'package:aral_project/Admin/TransactionPage/all_transactions.dart';
import 'package:aral_project/SharedComponents/app_bottom_bar.dart';
import 'package:aral_project/SharedComponents/end_drawer_menu.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/SharedComponents/menu_button.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_badge.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AdminRouting extends StatefulWidget {
  const AdminRouting({super.key});

  @override
  State<AdminRouting> createState() => _AdminRoutingState();
}

class _AdminRoutingState extends State<AdminRouting> {
  @override
  void initState() {
    super.initState();
    // Safely fetch transactions after the first frame is rendered
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<TransactionData>(context, listen: false).getTransactions();
    });
  }

  int _currentIndex = 0;
  final Set<int> _visited = {0};

  void _onTabChanged(int index) {
    setState(() {
      _currentIndex = index;
      _visited.add(index);
    });
  }

  /// "Import items" in the side menu: opens the Import page on top of the tabs.
  void _openImport() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ImportItemsPage()));
  }

  final List<String> _titles = [
    'Dashboard',
    'Transactions',
    'Reports',
    'Staff',
  ];

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      AdminDashboard(onNavigateToTransactions: _onTabChanged),
      const AllTransactionsPage(),
      const ReportsPage(), // Dina's Reports page (was a placeholder text)
      const StaffPage(), // approve / decline / deactivate stock keepers
    ];

    // The yellow number on the Staff tab = accounts waiting for approval.
    // `select` = rebuild this screen ONLY when that one number changes.
    final pendingCount = context.select<StaffProvider, int>(
      (s) => s.pendingCount,
    );

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text(_titles[_currentIndex]),
        actions: [
          const ConnectivityBadge(),
          const SizedBox(width: AppTheme.spaceSm),
          // The round letter replaces the burger icon: it opens the same side
          // menu (Import items · Change password · Log out).
          const MenuButton(),
          const SizedBox(width: AppTheme.spaceMd),
        ],
      ),
      endDrawer: EndDrawerMenu(isAdmin: true, onOpenImport: _openImport),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          for (int i = 0; i < screens.length; i++)
            _visited.contains(i)
                // TickerMode off = animations on hidden pages are paused.
                ? TickerMode(enabled: i == _currentIndex, child: screens[i])
                : const SizedBox.shrink(),
        ],
      ),
      // The pages. The dark pill = where you are. The yellow number on Staff
      // = accounts waiting for approval (hidden when nobody is waiting).
      // See SharedComponents/app_bottom_bar.dart.
      bottomNavigationBar: AppBottomBar(
        selectedIndex: _currentIndex,
        onSelected: _onTabChanged,
        destinations: [
          const AppBottomDestination(
            icon: Icons.grid_view_outlined,
            selectedIcon: Icons.grid_view_rounded,
            label: 'Dashboard',
          ),
          const AppBottomDestination(
            icon: Icons.list_alt_outlined,
            selectedIcon: Icons.list_alt_rounded,
            label: 'Transactions',
          ),
          const AppBottomDestination(
            icon: Icons.bar_chart_outlined,
            selectedIcon: Icons.bar_chart_rounded,
            label: 'Reports',
          ),
          AppBottomDestination(
            icon: Icons.groups_outlined,
            selectedIcon: Icons.groups_rounded,
            label: 'Staff',
            badgeCount: pendingCount,
          ),
        ],
      ),
    );
  }
}
