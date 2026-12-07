// Tests for the dashboard numbers (lib/Admin/DashboardPage/dashboard_stats.dart).
//
// Run:  flutter test test/dashboard_stats_test.dart
//
// A "unit test" feeds known data into a function and checks the answer.
// These need no phone and no Firebase: that is the point of keeping the
// counting logic out of the widget.

import 'package:aral_project/Admin/DashboardPage/dashboard_stats.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:flutter_test/flutter_test.dart';

// "Now" for every test: Sunday 6 December 2026, 19:26.
final DateTime kNow = DateTime(2026, 12, 6, 19, 26);

/// Builds a transaction with only the fields the dashboard cares about.
TransactionModel tx(
  String direction,
  int quantity,
  DateTime when, {
  bool reversed = false,
  String? reversalOf,
}) {
  return TransactionModel(
    numericId: when.millisecondsSinceEpoch,
    locationCode: 'A1',
    quantity: quantity,
    direction: direction,
    type: reversalOf == null ? 'transfer' : 'reversal',
    stockKeeperId: 'u1',
    timestamp: when,
    reversed: reversed,
    reversalOf: reversalOf,
  );
}

void main() {
  group('Today', () {
    test('adds IN and OUT, skips a reversal and the original it cancelled', () {
      final list = [
        tx('IN', 80, DateTime(2026, 12, 6, 12, 40)),
        tx('IN', 71, DateTime(2026, 12, 6, 10, 15)),
        tx('OUT', 20, DateTime(2026, 12, 6, 14, 5)),
        // OUT 150 that was reversed, and the IN 150 that reversed it:
        tx('OUT', 150, DateTime(2026, 12, 6, 9, 0), reversed: true),
        tx('IN', 150, DateTime(2026, 12, 6, 9, 30), reversalOf: 'abc'),
      ];

      final s = DashSummary.build(list, DashPeriod.today, now: kNow);

      expect(s.inTotal, 151);
      expect(s.outTotal, 20);
      expect(s.net, 131);
      expect(s.buckets.length, 6);
      expect(s.buckets[1].inQty, 71); // 10:15 → the "10" bar
      expect(s.buckets[2].inQty, 80); // 12:40 → the "12" bar
      expect(s.buckets[3].outQty, 20); // 14:05 → the "14" bar
      expect(s.highlight, 3); // the latest bar that has data
    });

    test('early and late scans land in the first and last bar', () {
      final list = [
        tx('IN', 5, DateTime(2026, 12, 6, 6, 30)),
        tx('OUT', 7, DateTime(2026, 12, 6, 19, 10)),
      ];
      final s = DashSummary.build(list, DashPeriod.today, now: kNow);
      expect(s.buckets.first.inQty, 5);
      expect(s.buckets.last.outQty, 7);
    });

    test('yesterday is not counted', () {
      final list = [tx('IN', 99, DateTime(2026, 12, 5, 11, 0))];
      final s = DashSummary.build(list, DashPeriod.today, now: kNow);
      expect(s.isEmpty, true);
      expect(s.highlight, 5); // nothing has data → the last bar
    });
  });

  group('Week', () {
    test('7 bars, oldest left, today right, 7 days ago excluded', () {
      final list = [
        tx('IN', 10, DateTime(2026, 12, 6, 8, 0)), //  today      → last bar
        tx('OUT', 5, DateTime(2026, 11, 30, 15, 0)), // 6 days ago → first bar
        tx('IN', 99, DateTime(2026, 11, 29, 15, 0)), // 7 days ago → excluded
        tx('IN', 42, DateTime(2026, 12, 7, 9, 0)), //   tomorrow   → excluded
      ];
      final s = DashSummary.build(list, DashPeriod.week, now: kNow);

      expect(s.buckets.length, 7);
      expect(s.inTotal, 10);
      expect(s.outTotal, 5);
      expect(s.buckets[6].inQty, 10);
      expect(s.buckets[0].outQty, 5);
      // 6 Dec 2026 is a Sunday, 30 Nov 2026 a Monday.
      expect(s.buckets[6].label, 'Sun');
      expect(s.buckets[0].label, 'Mon');
      expect(s.rangeLabel, 'Last 7 days · 30 Nov to 6 Dec');
    });
  });

  group('Month', () {
    test('4 weeks of 7 days, 28 days ago excluded', () {
      final list = [
        tx('OUT', 3, DateTime(2026, 12, 6, 9, 0)), //  day 0  → "This wk"
        tx('IN', 7, DateTime(2026, 11, 9, 9, 0)), //   day 27 → "3 wk ago"
        tx('IN', 50, DateTime(2026, 11, 8, 9, 0)), //  day 28 → excluded
        tx('IN', 11, DateTime(2026, 11, 29, 9, 0)), // day 7  → "Last wk"
      ];
      final s = DashSummary.build(list, DashPeriod.month, now: kNow);

      expect(s.buckets.length, 4);
      expect(s.buckets[3].outQty, 3);
      expect(s.buckets[0].inQty, 7);
      expect(s.buckets[2].inQty, 11);
      expect(s.inTotal, 18);
      expect(s.outTotal, 3);
    });
  });

  group('newestTransactions', () {
    test('returns the newest N, newest first', () {
      final list = [
        tx('IN', 1, DateTime(2026, 12, 1)),
        tx('IN', 2, DateTime(2026, 12, 5)),
        tx('IN', 3, DateTime(2026, 12, 3)),
        tx('IN', 4, DateTime(2026, 12, 6)),
        tx('IN', 5, DateTime(2026, 12, 2)),
      ];
      final top = newestTransactions(list, 3);
      expect(top.map((t) => t.quantity).toList(), [4, 2, 3]);
    });

    test('works with fewer items than N and with an empty list', () {
      expect(newestTransactions([], 3), isEmpty);
      final one = [tx('IN', 1, DateTime(2026, 12, 1))];
      expect(newestTransactions(one, 3).length, 1);
    });
  });
}