import 'dart:async';

import 'package:aral_project/Admin/providers/filter_provider.dart';
import 'package:aral_project/Admin/providers/firebase_staff_repository.dart';
import 'package:aral_project/Admin/providers/items_repository.dart';
import 'package:aral_project/Admin/providers/locations_repository.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/StockKeeper/providers/offline_catalog.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';
import 'package:aral_project/StockKeeper/providers/scan_flow_provider.dart';
import 'package:aral_project/StockKeeper/providers/transaction_pusher.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Every shared object of the app, made ONCE and handed down to all pages
/// with Provider (`context.read<X>()` / `context.watch<X>()`).
///
/// The ORDER matters: a provider can only read the ones listed above it.
///   1. services and repositories (plain objects, no UI updates)
///   2. the offline copy of items + locations (starts at once)
///   3. ChangeNotifiers (the pages rebuild when they change)
///   4. the offline save list + automatic sync (starts at once)
class AppProviders extends StatelessWidget {
  const AppProviders({super.key, required this.child});

  /// The app (MyApp) that can use all of these.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // 1. services and repositories
        Provider(create: (_) => StaffAuthService()),
        Provider(create: (_) => ItemsRepository()),
        Provider(create: (_) => LocationsRepository()),

        // 2. lazy: false = made at app start, not when a page first asks
        Provider<OfflineCatalog>(lazy: false, create: _createCatalog),

        // 3. ChangeNotifiers
        ChangeNotifierProvider(
          create: (context) => TransactionData(
            itemsRepo: context.read<ItemsRepository>(),
            locationsRepo: context.read<LocationsRepository>(),
          ),
        ),
        ChangeNotifierProvider(create: (_) => TransactionFilterProvider()),
        ChangeNotifierProvider(
          create: (_) => StaffProvider(repository: FirebaseStaffRepository()),
        ),
        ChangeNotifierProvider(
          create: (context) => ScanFlowProvider(
            itemsRepo: context.read<ItemsRepository>(),
            locationsRepo: context.read<LocationsRepository>(),
            catalog: context.read<OfflineCatalog>(),
          ),
        ),

        // 4. the offline save list (made at start so old saves sync)
        ChangeNotifierProvider(lazy: false, create: _createPendingSync),
      ],
      child: child,
    );
  }

  /// The phone's copy of items + locations (for scanning offline).
  /// Loads the saved copy, then refreshes it from Firebase when:
  ///   • the app starts online   • the internet comes back
  ///   • someone logs in (before login the rules refuse the read)
  static OfflineCatalog _createCatalog(BuildContext context) {
    final catalog = OfflineCatalog(
      itemsRepo: context.read<ItemsRepository>(),
      locationsRepo: context.read<LocationsRepository>(),
    );
    final connection = ConnectivityService.instance;

    unawaited(() async {
      await catalog.load();
      if (connection.isOnline.value) await catalog.refreshIfStale();
    }());

    connection.onConnectivityChanged.listen((online) {
      if (online) unawaited(catalog.refreshIfStale());
    });
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) unawaited(catalog.refreshIfStale(force: true));
    });
    return catalog;
  }

  /// Transactions saved on the phone, sent to Firebase when online.
  static PendingSyncProvider _createPendingSync(BuildContext context) {
    final pending = PendingSyncProvider(
      pusher: makePusher(
        context.read<TransactionData>(),
        context.read<StaffAuthService>(),
      ),
    );
    final connection = ConnectivityService.instance;

    pending.setOnline(connection.isOnline.value);
    unawaited(pending.load());
    connection.onConnectivityChanged.listen(pending.setOnline);
    return pending;
  }
}
