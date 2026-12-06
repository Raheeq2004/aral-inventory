import 'package:aral_project/Admin/DashboardPage/admin_dashboard.dart';
import 'package:aral_project/Admin/ImportPage/import_items_page.dart';
import 'package:aral_project/Admin/ReportsPage/reports_page.dart';
import 'package:aral_project/Admin/StaffPage/staff_page.dart';
import 'package:aral_project/Admin/TransactionPage/all_transactions.dart';
import 'package:aral_project/SharedComponents/end_drawer_menu.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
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

  void _onTabChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  /// "Import items" in the side menu: opens the Import page on top of the tabs.
  void _openImport() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ImportItemsPage()),
    );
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
          Builder(
            builder: (buttonContext) {
              return IconButton(
                onPressed: () {
                  Scaffold.of(buttonContext).openEndDrawer();
                },
                icon: const Icon(Icons.menu_rounded),
              );
            },
          ),
          const SizedBox(width: AppTheme.spaceMd),
        ],
      ),
      endDrawer: EndDrawerMenu(isAdmin: true, onOpenImport: _openImport),
      body: screens[_currentIndex],

      // NavigationBar = Material 3's bottom bar. Its look (mint pill behind
      // the selected icon, bold dark label) comes from `navigationBarTheme`
      // in theme.dart, so nothing is styled here.
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onTabChanged,
        destinations: <NavigationDestination>[
          const NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Dashboard',
          ),
          const NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt_rounded),
            label: 'Transactions',
          ),
          const NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Reports',
          ),
          NavigationDestination(
            // Badge = the small bubble with the number. YELLOW now (= waiting
            // for approval, the same meaning as a Pending chip) with dark text.
            // Hidden when nobody is waiting.
            icon: Badge(
              isLabelVisible: pendingCount > 0,
              backgroundColor: AppTheme.warningBorder,
              textColor: AppTheme.textColorPrimary,
              label: Text('$pendingCount'),
              child: const Icon(Icons.groups_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: pendingCount > 0,
              backgroundColor: AppTheme.warningBorder,
              textColor: AppTheme.textColorPrimary,
              label: Text('$pendingCount'),
              child: const Icon(Icons.groups_rounded),
            ),
            label: 'Staff',
          ),
        ],
      ),
    );
  }
}