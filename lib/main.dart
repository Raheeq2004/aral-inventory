import 'dart:async';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/admin_routing.dart';
import 'package:aral_project/Admin/providers/filter_provider.dart';
import 'package:aral_project/Admin/providers/items_repository.dart';
import 'package:aral_project/Admin/providers/locations_repository.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/staff_repository.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Landing/landing_page.dart';
import 'package:aral_project/StockKeeper/Step1Page/scan_product_page.dart';

import 'package:aral_project/StockKeeper/providers/offline_catalog.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';
import 'package:aral_project/StockKeeper/providers/scan_flow_provider.dart';
import 'package:aral_project/StockKeeper/worker_routing.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:aral_project/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

void main() async {
  // 1. Ensure Flutter bindings are initialized
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Initialize Firebase FIRST before running the app
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    MultiProvider(
      providers: [
        // ONE shared items / locations repository for the whole app
        // (TransactionData and the Reports page use the same instances).
        Provider(create: (_) => ItemsRepository()),
        Provider(create: (_) => LocationsRepository()),
        // STOCK KEEPER: a copy of items + locations kept on the phone, so
        // scanning works with no internet. lazy: false → it starts at app
        // launch (not when the first page asks for it).
        Provider<OfflineCatalog>(
          lazy: false,
          create: (context) {
            final catalog = OfflineCatalog(
              itemsRepo: context.read<ItemsRepository>(),
              locationsRepo: context.read<LocationsRepository>(),
            );
            unawaited(() async {
              await catalog.load(); // the saved copy: instant, works offline
              final online = await ConnectivityService.instance
                  .checkInitialConnection();
              if (online) await catalog.refreshIfStale(); // fresh copy
            }());
            // back online → refresh (skipped if the copy is still fresh)
            ConnectivityService.instance.onConnectivityChanged.listen((
              online,
            ) {
              if (online) unawaited(catalog.refreshIfStale());
            });
            return catalog;
          },
        ),
        ChangeNotifierProvider(
          create: (context) => TransactionData(
            itemsRepo: context.read<ItemsRepository>(),
            locationsRepo: context.read<LocationsRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => TransactionFilterProvider(),
        ),
        // ADMIN: the Staff page (approve / decline / deactivate keepers).
        // UI first: FakeStaffRepository = demo data in memory. When Raheeq
        // decides the Firebase fields, write a real repository and swap it
        // HERE: nothing else changes.
        // lazy: false → loaded at start, so the red badge count is ready.
        ChangeNotifierProvider(
          lazy: false,
          create: (_) => StaffProvider(repository: FakeStaffRepository()),
        ),
        // STOCK KEEPER: the scan flow (Step 1 product → Step 2 location →
        // Step 3 quantity). Uses the SAME items repository as the admin.
        ChangeNotifierProvider(
          create: (context) => ScanFlowProvider(
            itemsRepo: context.read<ItemsRepository>(),
            locationsRepo: context.read<LocationsRepository>(),
            catalog: context.read<OfflineCatalog>(),
          ),
        ),
        // STOCK KEEPER: transactions saved offline + their sync status.
        // lazy: false → created at app start, so the saved list is loaded
        // (and leftovers are sent) right away, not on first use.
        ChangeNotifierProvider(
          lazy: false,
          create: (context) {
            final txData = context.read<TransactionData>();
            final pending = PendingSyncProvider(
              // the REAL send: same call the quantity page makes when online
              pusher: (t) async {
                final item = t.item;
                if (item == null) return 'Missing item data';
                try {
                  await txData
                      .createTransaction(
                        item: item,
                        locationCode: t.location,
                        direction: t.direction,
                        quantity: t.quantity,
                        stockKeeperId: 'StockKeeper',
                        type: t.type,
                        timestamp: t.savedAt, // real time it was made
                      )
                      .timeout(const Duration(seconds: 20));
                  return null; // success
                } on InsufficientStockException catch (e) {
                  return e.message;
                } on TimeoutException {
                  return 'Connection timed out';
                } catch (_) {
                  return 'Could not reach the server';
                }
              },
            );
            // startup: find out the REAL connection state first, then load
            // the list saved on the phone (load() sends leftovers if online)
            unawaited(() async {
              final online = await ConnectivityService.instance
                  .checkInitialConnection();
              pending.setOnline(online);
              await pending.load();
            }());
            // going back online starts the sync, from any page
            ConnectivityService.instance.onConnectivityChanged.listen(
              pending.setOnline,
            );
            return pending;
          },
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aral Inventory',
      theme: AppTheme.lightTheme,
      // WHICH APP OPENS FIRST (must match an entry in the routes map):
      //   '/adminRouting' → the admin pages (Dashboard … Staff)
      //   '/itemScanPage' → the stock keeper pages
      initialRoute: '/adminRouting',
      routes: {
        '/adminRouting': (context) => const AdminRouting(),
        '/itemScanPage': (context) => const WorkerRouting(
          title: 'Product Scanner',
          child: ScanProductPage(),
        ),
        '/landingPage': (context) => const LandingPage(),
      },
      //home: const LandingPage(),
    );
  }
}