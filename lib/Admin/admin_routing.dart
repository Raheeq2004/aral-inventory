import 'package:aral_project/Admin/DashboardPage/admin_dashboard.dart';
import 'package:aral_project/Admin/ImportPage/import_items_page.dart';
import 'package:aral_project/Admin/ReportsPage/reports_page.dart';
import 'package:aral_project/Admin/StaffPage/staff_page.dart';
import 'package:aral_project/Admin/TransactionPage/all_transactions.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/SharedComponents/app_bottom_bar.dart';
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
          // The round letter replaces the burger icon: it opens the same side
          // menu (Import items · Change password · Log out).
          const _AccountButton(),
          const SizedBox(width: AppTheme.spaceMd),
        ],
      ),
      endDrawer: EndDrawerMenu(isAdmin: true, onOpenImport: _openImport),
      body: screens[_currentIndex],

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

/// The round dark letter at the top right (the admin's first initial).
/// Tap → opens the side menu: Import items · Change password · Log out.
///
/// A small widget of its own because it needs the account name, and because
/// `Scaffold.of(context)` must be called from BELOW the Scaffold (this
/// widget's context is; the `build` of _AdminRoutingState is not, which is
/// why the old burger needed a `Builder`).
class _AccountButton extends StatelessWidget {
  const _AccountButton();

  @override
  Widget build(BuildContext context) {
    // The name was saved on the account at sign-up; an account created by
    // hand may have none → "A" for Admin.
    final String name =
        (context.read<StaffAuthService>().currentUser?.displayName ?? '')
            .trim();
    final String letter = name.isEmpty ? 'A' : name[0].toUpperCase();

    return Semantics(
      button: true,
      label: 'Account menu',
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => Scaffold.of(context).openEndDrawer(),
        radius: 28,
        // 48 x 48 = the comfortable touch size, the circle inside is 36.
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              // AURORA: a mint circle with a thin green ring and a dark
              // green letter (it was a black circle with a white letter).
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primaryContainer,
                border: Border.all(
                  color: AppTheme.green300,
                  width: AppTheme.borderMedium,
                ),
              ),
              child: Text(
                letter,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}