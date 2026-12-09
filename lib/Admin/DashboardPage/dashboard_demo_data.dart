// =====================================================================
// ⚠️  TEMPORARY · DEMO DATA FOR THE DASHBOARD  ⚠️
// =====================================================================
//
// WHY this file exists:
//   For the demo, the Dashboard should look like a warehouse that has been
//   working for weeks. This file invents ~4 weeks of plausible transactions
//   and adds them to the real ones, ONLY for the Dashboard's numbers, chart
//   and "Recent activity".
//
// HOW TO TURN IT OFF (after the demo):
//   change  kDemoData = true  →  kDemoData = false  (line below).
//   Nothing else. The Dashboard then uses the real transactions only.
//
// SAFE BY DESIGN:
//   • Nothing is written to Firebase. These are objects in memory only.
//   • Every fake transaction has an id starting with "demo-", so the app can
//     recognise it. Tapping a fake row in "Recent activity" does nothing
//     (opening the detail page could let someone edit / reverse a
//     transaction that does not exist).
//   • Transactions page, Reports page and the rest of the app show the REAL
//     data only.
//   • The numbers are the same all day: the random generator is seeded with
//     today's date, so refreshing the page does not change them.
//
// DO NOT merge to main while this is true.
// =====================================================================

import 'dart:math';

import 'package:aral_project/Admin/Models/transactions_model.dart';

/// THE switch. true = fake transactions are mixed in; false = real only.
const bool kDemoData = false;

/// Every fake transaction id starts with this.
const String kDemoIdPrefix = 'demo-';

/// Names shown for the fake workers when the app has no approved staff
/// accounts to borrow real ones from.
const Map<String, String> kDemoWorkerNames = {
  'demo-sara': 'Sara M.',
  'demo-omar': 'Omar K.',
};

/// True for a transaction made by this file.
bool isDemoTransaction(TransactionModel tx) =>
    tx.transactionId?.startsWith(kDemoIdPrefix) ?? false;

// A small record of "an item that moved": code, name, where it lives.
// `typedef` + a record = a quick bundle of 3 values without writing a class.
typedef _DemoItem = ({String code, String name, String location});

// Used only when the real transactions have too few items to copy from.
const List<_DemoItem> _fallbackItems = [
  (code: 'ITM-0107', name: '', location: 'Rack A1'),
  (code: 'ITM-0233', name: '', location: 'Rack A4'),
  (code: 'ITM-0188', name: '', location: 'Rack A2'),
  (code: 'ITM-0412', name: '', location: 'Shelf B3'),
  (code: 'ITM-0310', name: '', location: 'Shelf B1'),
  (code: 'ITM-0099', name: '', location: 'Rack C2'),
];

/// Returns [real] plus about four weeks of invented transactions.
///
///   [workerIds]  ids of REAL approved staff, so the rows show real names
///                ("Sara M."). Empty → two made-up workers.
///   [now]        only for tests; the app leaves it empty.
List<TransactionModel> withDemoData(
  List<TransactionModel> real, {
  List<String> workerIds = const [],
  DateTime? now,
}) {
  if (!kDemoData) return real;

  final DateTime clock = now ?? DateTime.now();

  // ---- 1) Borrow real item codes + locations, so the demo matches the
  //         items the instructor can see on the other pages. -------------
  final Set<String> seen = {};
  final List<_DemoItem> items = [];
  for (final TransactionModel tx in real) {
    if (tx.itemCode.isEmpty || tx.locationCode.isEmpty) continue;
    if (seen.add(tx.itemCode)) {
      items.add((
        code: tx.itemCode,
        name: tx.itemName,
        location: tx.locationCode,
      ));
    }
    if (items.length >= 8) break;
  }
  if (items.length < 4) {
    for (final _DemoItem f in _fallbackItems) {
      if (seen.add(f.code)) items.add(f);
    }
  }

  final List<String> workers = workerIds.isEmpty
      ? kDemoWorkerNames.keys.toList()
      : workerIds.take(3).toList();

  // ---- 2) A random generator with a FIXED seed (today's date): same
  //         numbers all day, new numbers tomorrow. ------------------------
  final Random rnd = Random(clock.year * 10000 + clock.month * 100 + clock.day);

  final List<TransactionModel> fake = [];
  int counter = 0;

  for (int daysAgo = 0; daysAgo < 28; daysAgo++) {
    final DateTime day = DateTime(clock.year, clock.month, clock.day - daysAgo);

    // Friday and Saturday are the weekend: much quieter.
    final bool weekend =
        day.weekday == DateTime.friday || day.weekday == DateTime.saturday;
    final int count = daysAgo == 0
        ? 6
        : (weekend ? 1 + rnd.nextInt(2) : 4 + rnd.nextInt(5));

    for (int k = 0; k < count; k++) {
      // Draw EVERY random number first, then decide to skip, so the
      // sequence never depends on the time of day.
      final int hour = 8 + rnd.nextInt(10); //      08:00 – 17:59
      final int minute = rnd.nextInt(60);
      final bool isIn = rnd.nextDouble() < 0.58; // a bit more IN than OUT
      final int quantity = isIn
          ? (2 + rnd.nextInt(22)) *
                5 //  IN : 10 … 115
          : (1 + rnd.nextInt(12)) * 5; //  OUT:  5 …  60
      final _DemoItem item = items[rnd.nextInt(items.length)];
      final String worker = workers[rnd.nextInt(workers.length)];

      final DateTime when = DateTime(
        day.year,
        day.month,
        day.day,
        hour,
        minute,
      );
      if (when.isAfter(clock)) continue; // no transactions from the future

      counter++;
      fake.add(
        TransactionModel(
          transactionId: '$kDemoIdPrefix$counter',
          numericId: 900000000 + counter,
          locationCode: item.location,
          quantity: quantity,
          direction: isIn ? 'IN' : 'OUT',
          type: isIn ? 'received' : 'issued',
          stockKeeperId: worker,
          timestamp: when,
          itemCode: item.code,
          itemName: item.name,
        ),
      );
    }
  }

  return [...real, ...fake];
}
